// Register in 4 steps (email, code, organization, password) for the client
// login page. This file is part of login_page.dart, so it shares its colors,
// fonts and widgets (_GradientButton, _Reveal, _LegalNotice, ...).
//
// Setup in login_page.dart (3 small edits):
//   1. import 'package:flutter/services.dart';
//   2. part 'login_page_steps.dart';          (right after the imports)
//   3. In LoginPage:
//        State<LoginPage> createState() => _LoginPageStepsState();
//
// Register flow:
//   1. Email          -> POST /api/send-otp
//   2. 6-digit code   -> POST /api/verify-otp   (gives verification_token)
//   3. Organization   -> name, address, contact (no API call yet)
//   4. Password       -> POST /api/register
//
// Forgot password (3 steps, in a dialog with the same look):
//   1. Email          -> POST /api/forgot-password
//   2. 6-digit code   (checked together with the new password)
//   3. New password   -> POST /api/reset-password

part of 'login_page.dart';

class _LoginPageStepsState extends State<LoginPage>
    with TickerProviderStateMixin {
  // One form key per mode, so switching clears old validation messages.
  final _loginKey = GlobalKey<FormState>();
  final _registerKey = GlobalKey<FormState>();
  GlobalKey<FormState> get _formKey => _registerMode ? _registerKey : _loginKey;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();
  final _code = TextEditingController();
  final _orgName = TextEditingController();
  final _address = TextEditingController();
  final _contact = TextEditingController();

  // Secure storage for the remembered email.
  static const _storage = FlutterSecureStorage();
  static const _rememberKey = 'remembered_email';

  late final AnimationController _entrance;
  late final AnimationController _float;
  late final AnimationController _shake;

  bool _registerMode = false; // false = log in, true = create account
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _remember = true;
  bool _loading = false;
  String? _error;

  // Register steps: 0 email, 1 code, 2 organization, 3 password.
  static const _stepLabels = ['Email', 'Verify', 'Details', 'Password'];
  int _step = 0;
  bool _sendingCode = false;
  String? _verificationToken; // from verify-otp, valid for 15 minutes
  int _resendIn = 0; // seconds until "Resend code" is allowed again
  Timer? _resendTimer;

  // The strength label only shows while typing (see _onPasswordChanged).
  bool _showStrength = false;
  Timer? _strengthTimer;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat(reverse: true);
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    // Hide the strength label as soon as the password field loses focus.
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus && _showStrength && mounted) {
        _strengthTimer?.cancel();
        setState(() => _showStrength = false);
      }
    });

    _loadRememberedEmail();
  }

  Future<void> _loadRememberedEmail() async {
    final saved = await _storage.read(key: _rememberKey);
    if (saved != null && saved.isNotEmpty && mounted) {
      setState(() {
        _email.text = saved;
        _remember = true;
      });
    }
  }

  @override
  void dispose() {
    _strengthTimer?.cancel();
    _resendTimer?.cancel();
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    _confirm.dispose();
    _confirmFocus.dispose();
    _code.dispose();
    _orgName.dispose();
    _address.dispose();
    _contact.dispose();
    _entrance.dispose();
    _float.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _onPasswordChanged(String value) {
    _strengthTimer?.cancel();
    setState(() => _showStrength = value.isNotEmpty);
    if (value.isEmpty) return;
    _strengthTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showStrength = false);
    });
  }

  void _toast(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, style: _body(size: 14, color: Colors.white)),
        backgroundColor: error ? _errorFg : _primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// POSTs JSON and returns the status code and decoded body.
  Future<(int, Map<String, dynamic>)> _post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final res = await http
        .post(
          Uri.parse(ApiConfig.endpoint(path)),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      body = {'message': 'Unexpected server response (${res.statusCode}).'};
    }
    return (res.statusCode, body);
  }

  /// Laravel field errors if there are any, otherwise the message.
  String _messageFrom(int status, Map<String, dynamic> body) {
    if (status >= 500) {
      return 'Something went wrong on the server. Please try again later.';
    }
    if (status == 429) return 'Too many attempts. Please wait and try again.';
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      return errors.values
          .expand((e) => e is List ? e.map((x) => '$x') : ['$e'])
          .join(' ');
    }
    return body['message']?.toString() ?? 'Something went wrong.';
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _sendingCode = false;
      _error = message;
    });
    _shake.forward(from: 0);
  }

  // ---------------------------------------------------------------- Login

  Future<void> _login() async {
    if (_loading) return;
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);

    try {
      final auth = AuthService.instance;
      final user = await auth.login(
        _email.text,
        _password.text,
        remember: _remember,
      );
      if (!mounted) return;

      // Remember the email only. The password is never saved.
      try {
        if (_remember) {
          await _storage.write(key: _rememberKey, value: _email.text.trim());
        } else {
          await _storage.delete(key: _rememberKey);
        }
      } catch (_) {}

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, auth.homeRouteFor(user));
    } on ApiException catch (e) {
      _fail(_loginError(e));
    } catch (_) {
      _fail('Something went wrong. Please try again.');
    }
  }

  /// The text for the red box when login fails.
  String _loginError(ApiException e) {
    switch (e.statusCode) {
      // Wrong email or password. The backend answers 422 with a generic
      // "Validation failed.", so show a clear message instead.
      case 401:
      case 422:
        return 'Incorrect email or password. Please try again.';
      case 429:
        return 'Too many login attempts. Please wait before trying again.';
      default:
        // 403: pending, rejected (with the reason) or deactivated account,
        // shown exactly as the backend words it.
        if (e.statusCode case final int code when code >= 500) {
          return 'Something went wrong on the server. Please try again later.';
        }
        return e.message;
    }
  }

  /// Switch between the log in form and the create account form.
  void _switchMode() {
    if (_loading) return;
    _resendTimer?.cancel();
    setState(() {
      _registerMode = !_registerMode;
      _error = null;
      _step = 0;
      _verificationToken = null;
      _resendIn = 0;
      _code.clear();
      _password.clear();
      _confirm.clear();
      _hidePassword = true;
      _hideConfirm = true;
      _showStrength = false;
    });
  }

  // ------------------------------------------------------------- Register

  /// The main button's action for the current step.
  void _onPrimary() {
    switch (_step) {
      case 0:
        _sendCode();
      case 1:
        _verifyCode();
      case 2:
        _toPasswordStep();
      default:
        _register();
    }
  }

  void _goToStep(int step) {
    if (_loading || _sendingCode) return;
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  /// Step 1: email the 6-digit code (also used by "Resend code").
  Future<void> _sendCode() async {
    if (_sendingCode) return;
    setState(() => _error = null);
    if (_step == 0 && !_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _sendingCode = true);
    try {
      final (status, body) = await _post('send-otp', {
        'email': _email.text.trim(),
      });
      if (!mounted) return;

      if (status == 200 && body['success'] == true) {
        setState(() {
          _sendingCode = false;
          _step = 1;
          _code.clear();
        });
        _startResendCooldown();
        _toast('We sent a 6-digit code to ${_email.text.trim()}.');
        return;
      }
      _fail(_messageFrom(status, body)); // e.g. 409: already registered
    } on TimeoutException {
      _fail('The server took too long to respond. Try again.');
    } catch (_) {
      _fail('Cannot reach the server. Check your internet or API URL.');
    }
  }

  /// Step 2: check the code and keep the verification token.
  Future<void> _verifyCode() async {
    if (_loading) return;
    setState(() => _error = null);
    if (!RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) {
      _fail('Enter the 6-digit code from your email.');
      return;
    }

    setState(() => _loading = true);
    try {
      final (status, body) = await _post('verify-otp', {
        'email': _email.text.trim(),
        'code': _code.text.trim(),
      });
      if (!mounted) return;

      if (status == 200 && body['success'] == true) {
        setState(() {
          _loading = false;
          _verificationToken =
              (body['data'] as Map)['verification_token'] as String;
          _step = 2;
        });
        return;
      }
      _code.clear();
      _fail(_messageFrom(status, body)); // "Invalid or expired code."
    } on TimeoutException {
      _fail('The server took too long to respond. Try again.');
    } catch (_) {
      _fail('Cannot reach the server. Check your internet or API URL.');
    }
  }

  /// Step 3: organization details are checked here, then sent in step 4.
  void _toPasswordStep() {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }
    _goToStep(3);
  }

  /// Step 4: create the organization and its account.
  Future<void> _register() async {
    if (_loading) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);
    try {
      final (status, body) = await _post('register', {
        'email': _email.text.trim(),
        'verification_token': _verificationToken,
        'client_name': _orgName.text.trim(),
        if (_address.text.trim().isNotEmpty)
          'client_address': _address.text.trim(),
        if (_contact.text.trim().isNotEmpty)
          'client_contact': _contact.text.trim(),
        'password': _password.text,
        'password_confirmation': _confirm.text,
      });
      if (!mounted) return;

      if (status == 201 && body['success'] == true) {
        _resendTimer?.cancel();
        setState(() {
          _loading = false;
          _registerMode = false;
          _step = 0;
          _verificationToken = null;
          for (final c in [
            _orgName,
            _address,
            _contact,
            _code,
            _password,
            _confirm,
          ]) {
            c.clear();
          }
        });
        _toast(_messageFrom(status, body)); // "...awaiting admin approval."
        return;
      }

      // 400 = the 15-minute verification expired: verify the email again.
      if (status == 400) {
        setState(() {
          _step = 0;
          _verificationToken = null;
        });
      }
      _fail(_messageFrom(status, body));
    } on TimeoutException {
      _fail('The server took too long to respond. Try again.');
    } catch (_) {
      _fail('Cannot reach the server. Check your internet or API URL.');
    }
  }

  Future<void> _forgotPassword() async {
    final email = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Theme(
        data: _withFonts(Theme.of(context)),
        child: _ResetPasswordDialog(email: _email.text.trim()),
      ),
    );
    if (email == null || !mounted) return;
    _email.text = email;
    _password.clear();
    _toast('Password reset. You can now log in.');
  }

  void _goHome() => Navigator.pushReplacementNamed(context, '/');

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return Theme(
      data: _withFonts(Theme.of(context)),
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            _SoftBackground(float: _float),
            Positioned.fill(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(wide ? 40 : 20, 20, 20, 0),
                    child: _Reveal(
                      controller: _entrance,
                      begin: 0,
                      end: 0.4,
                      offset: -16,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _goHome,
                          child: const StickerLogo(size: 52),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: _Reveal(
                      controller: _entrance,
                      begin: 0,
                      end: 0.7,
                      offset: 40,
                      child: Container(
                        padding: EdgeInsets.all(wide ? 28 : 24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.05),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _primary.withValues(alpha: 0.14),
                              blurRadius: 60,
                              offset: const Offset(0, 24),
                            ),
                          ],
                        ),
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          alignment: Alignment.topCenter,
                          child: _shaking(_buildForm(context)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shaking(Widget child) {
    return AnimatedBuilder(
      animation: _shake,
      child: child,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 5) * 10 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }

  // Title and subtitle for the current screen.
  (String, String) get _heading {
    if (!_registerMode) {
      return ('Welcome back', 'Log in to manage surveys and view responses.');
    }
    return switch (_step) {
      0 => (
        'Create account',
        'Start with your email. We will send a code to verify it.',
      ),
      1 => (
        'Check your email',
        'We sent a 6-digit code to ${_email.text.trim()}.',
      ),
      2 => ('Organization details', 'Tell us about your organization.'),
      _ => (
        'Set a password',
        'An admin will review your registration before you can log in.',
      ),
    };
  }

  Widget _buildForm(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    final (title, subtitle) = _heading;

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: _primary),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFAFBFE),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          labelStyle: _body(size: 14, color: _muted),
          floatingLabelStyle: _body(size: 14, color: _primary),
          errorStyle: _body(size: 12.5, color: _errorFg),
          prefixIconColor: WidgetStateColor.resolveWith(
            (states) =>
                states.contains(WidgetState.focused) ? _primary : _muted,
          ),
          border: border(_border),
          enabledBorder: border(_border),
          focusedBorder: border(_primary, 2),
          errorBorder: border(_errorFg),
          focusedErrorBorder: border(_errorFg, 2),
        ),
      ),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_registerMode) ...[
                _StepProgress(current: _step, labels: _stepLabels),
                const SizedBox(height: 22),
              ],
              _Reveal(
                controller: _entrance,
                begin: 0.1,
                end: 0.5,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: _display(size: 26, height: 1.2, letterSpacing: -0.7),
                ),
              ),
              const SizedBox(height: 8),
              _Reveal(
                controller: _entrance,
                begin: 0.15,
                end: 0.55,
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: _body(size: 14, color: _muted, height: 1.55),
                ),
              ),
              const SizedBox(height: 20),
              _errorBox(),
              if (_registerMode)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0.06, 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _registerStep(),
                  ),
                )
              else
                _loginFields(),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _registerMode
                        ? 'Already have an account?'
                        : "Don't have an account?",
                    style: _body(size: 14, color: _muted),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _switchMode,
                    style: TextButton.styleFrom(
                      foregroundColor: _primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      textStyle: _body(size: 14, weight: FontWeight.w600),
                    ),
                    child: Text(_registerMode ? 'Log in' : 'Register'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _Reveal(
                controller: _entrance,
                begin: 0.55,
                end: 0.95,
                child: _LegalNotice(
                  action: _registerMode ? 'creating an account' : 'logging in',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorBox() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: _error == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _errorBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _errorFg.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 20,
                        color: _errorFg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: _body(size: 14, color: _errorFg, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  // ---- Shared fields --------------------------------------------------

  Widget _emailField({required VoidCallback onSubmit}) {
    return TextFormField(
      controller: _email,
      enabled: !_loading && !_sendingCode,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      style: _body(size: 14, color: _ink),
      onFieldSubmitted: (_) => onSubmit(),
      decoration: const InputDecoration(
        labelText: 'Email',
        prefixIcon: Icon(Icons.mail_outline_rounded),
      ),
      validator: (v) {
        final value = v?.trim() ?? '';
        if (value.isEmpty) return 'Enter your email';
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
          return 'Enter a valid email';
        }
        return null;
      },
    );
  }

  Widget _passwordField({required bool isNew, required VoidCallback onSubmit}) {
    return TextFormField(
      controller: _password,
      focusNode: _passwordFocus,
      enabled: !_loading,
      obscureText: _hidePassword,
      textInputAction: isNew ? TextInputAction.next : TextInputAction.done,
      autofillHints: [
        isNew ? AutofillHints.newPassword : AutofillHints.password,
      ],
      style: _body(size: 14, color: _ink),
      onChanged: isNew ? _onPasswordChanged : null,
      onFieldSubmitted: (_) => onSubmit(),
      decoration: InputDecoration(
        labelText: 'Password',
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isNew)
              Builder(
                builder: (context) {
                  final strength = _showStrength
                      ? _passwordStrength(_password.text)
                      : null;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: strength == null
                        ? const SizedBox.shrink(key: ValueKey('none'))
                        : Text(
                            strength.label,
                            key: ValueKey(strength.label),
                            style: _body(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: strength.color,
                            ),
                          ),
                  );
                },
              ),
            IconButton(
              tooltip: _hidePassword ? 'Show password' : 'Hide password',
              icon: Icon(
                _hidePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
            ),
          ],
        ),
      ),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Enter your password';
        if (isNew && v.length < 8) return 'Use at least 8 characters';
        return null;
      },
    );
  }

  /// Back (outlined) + main action (gradient), side by side.
  Widget _stepButtons({
    required String label,
    required bool loading,
    VoidCallback? onBack,
  }) {
    final main = _GradientButton(
      label: label,
      loading: loading,
      onPressed: _onPrimary,
    );
    if (onBack == null) return main;

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: (_loading || _sendingCode) ? null : onBack,
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: _body(size: 15, weight: FontWeight.w600),
              ),
              child: const Text('Back'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(flex: 3, child: main),
      ],
    );
  }

  // ---- Login ------------------------------------------------------------

  Widget _loginFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Reveal(
          controller: _entrance,
          begin: 0.25,
          end: 0.65,
          child: _emailField(onSubmit: () => _passwordFocus.requestFocus()),
        ),
        const SizedBox(height: 16),
        _Reveal(
          controller: _entrance,
          begin: 0.32,
          end: 0.72,
          child: _passwordField(isNew: false, onSubmit: _login),
        ),
        const SizedBox(height: 8),
        _Reveal(
          controller: _entrance,
          begin: 0.4,
          end: 0.8,
          child: Row(
            children: [
              Checkbox(
                value: _remember,
                activeColor: _primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: _loading
                    ? null
                    : (v) => setState(() => _remember = v ?? false),
              ),
              Text('Remember me', style: _body(size: 13.5, color: _muted)),
              const Spacer(),
              TextButton(
                onPressed: _loading ? null : _forgotPassword,
                style: TextButton.styleFrom(
                  foregroundColor: _primary,
                  textStyle: _body(size: 14, weight: FontWeight.w500),
                ),
                child: const Text('Forgot password?'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Reveal(
          controller: _entrance,
          begin: 0.5,
          end: 0.9,
          child: _GradientButton(
            label: 'Log in',
            loading: _loading,
            onPressed: _login,
          ),
        ),
      ],
    );
  }

  // ---- Register steps -----------------------------------------------------

  Widget _registerStep() {
    switch (_step) {
      // 1. Email
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _emailField(onSubmit: _sendCode),
            const SizedBox(height: 20),
            _stepButtons(label: 'Send code', loading: _sendingCode),
          ],
        );

      // 2. Six-digit code
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _OtpBoxes(
              controller: _code,
              enabled: !_loading,
              hasError: _error != null,
              onCompleted: _verifyCode,
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Didn't get the code?",
                  style: _body(size: 13.5, color: _muted),
                ),
                TextButton(
                  onPressed: (_resendIn > 0 || _sendingCode || _loading)
                      ? null
                      : _sendCode,
                  style: TextButton.styleFrom(
                    foregroundColor: _primary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 36),
                    textStyle: _body(size: 13.5, weight: FontWeight.w600),
                  ),
                  child: Text(
                    _sendingCode
                        ? 'Sending...'
                        : _resendIn > 0
                        ? 'Resend in ${_resendIn}s'
                        : 'Resend code',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _stepButtons(
              label: 'Verify',
              loading: _loading,
              onBack: () => _goToStep(0),
            ),
          ],
        );

      // 3. Organization details
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _orgName,
              enabled: !_loading,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: _body(size: 14, color: _ink),
              decoration: const InputDecoration(
                labelText: 'Organization name',
                prefixIcon: Icon(Icons.apartment_rounded),
              ),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return 'Enter your organization name';
                if (value.length > 150) return 'Use 150 characters or fewer';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              enabled: !_loading,
              textInputAction: TextInputAction.next,
              maxLength: 500,
              style: _body(size: 14, color: _ink),
              decoration: const InputDecoration(
                labelText: 'Address (optional)',
                prefixIcon: Icon(Icons.location_on_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contact,
              enabled: !_loading,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              maxLength: 20,
              onFieldSubmitted: (_) => _toPasswordStep(),
              style: _body(size: 14, color: _ink),
              decoration: const InputDecoration(
                labelText: 'Contact number (optional)',
                prefixIcon: Icon(Icons.phone_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 20),
            // No Back here: the email is already verified.
            _stepButtons(label: 'Next', loading: false),
          ],
        );

      // 4. Password
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _passwordField(
              isNew: true,
              onSubmit: () => _confirmFocus.requestFocus(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              focusNode: _confirmFocus,
              enabled: !_loading,
              obscureText: _hideConfirm,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              style: _body(size: 14, color: _ink),
              onFieldSubmitted: (_) => _register(),
              decoration: InputDecoration(
                labelText: 'Confirm password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _hideConfirm ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hideConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Confirm your password';
                if (v != _password.text) return 'Passwords do not match';
                return null;
              },
            ),
            const SizedBox(height: 20),
            _stepButtons(
              label: 'Create account',
              loading: _loading,
              onBack: () => _goToStep(2),
            ),
          ],
        );
    }
  }
}

/// Numbered circles joined by lines: done = check, current = filled,
/// upcoming = pale.
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.current, required this.labels});

  final int current;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < labels.length; i++) {
      if (i > 0) {
        children.add(
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 13),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: i <= current
                    ? _primary
                    : _primary.withValues(alpha: 0.18),
              ),
            ),
          ),
        );
      }

      final done = i < current;
      final active = i == current;
      children.add(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done || active
                    ? _primary
                    : _primary.withValues(alpha: 0.12),
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: Colors.white,
                    )
                  : Text(
                      '${i + 1}',
                      style: _body(
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: active ? Colors.white : _primary,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              labels[i],
              style: _body(
                size: 11.5,
                weight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? _ink : _muted,
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label: 'Step ${current + 1} of ${labels.length}: ${labels[current]}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// Six boxes for the code. One hidden text field takes the typing, so
/// paste, backspace and phone autofill all work.
class _OtpBoxes extends StatefulWidget {
  const _OtpBoxes({
    required this.controller,
    required this.onCompleted,
    this.enabled = true,
    this.hasError = false,
  });

  final TextEditingController controller;
  final VoidCallback onCompleted;
  final bool enabled;
  final bool hasError;

  @override
  State<_OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<_OtpBoxes> {
  static const _length = 6;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focus.addListener(_refresh);
    // Ready to type as soon as the step opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;

    return Semantics(
      label: 'Verification code, $_length digits',
      child: SizedBox(
        height: 56,
        child: Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < _length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _box(i, text)),
                ],
              ],
            ),
            // The real input, invisible, covering the boxes.
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(_length),
                  ],
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                  ),
                  onChanged: (v) {
                    if (v.length == _length) widget.onCompleted();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(int i, String text) {
    final filled = i < text.length;
    final active =
        _focus.hasFocus && (i == text.length || (i == _length - 1 && filled));

    final color = widget.hasError
        ? _errorFg
        : active
        ? _primary
        : _border;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBFE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: active ? 2 : 1),
      ),
      child: Text(
        filled ? text[i] : '',
        style: _display(size: 22, weight: FontWeight.w700),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Forgot password: same card style, progress bar, code boxes and buttons as
// the register steps.
// ---------------------------------------------------------------------------

/// POSTs JSON and returns the status code and decoded body.
Future<(int, Map<String, dynamic>)> _postJson(
  String path,
  Map<String, dynamic> data,
) async {
  final res = await http
      .post(
        Uri.parse(ApiConfig.endpoint(path)),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(data),
      )
      .timeout(const Duration(seconds: 15));
  try {
    return (res.statusCode, jsonDecode(res.body) as Map<String, dynamic>);
  } catch (_) {
    return (res.statusCode, <String, dynamic>{});
  }
}

/// A friendly message from a Laravel response.
String _apiError(int status, Map<String, dynamic> body) {
  if (status >= 500) {
    return 'Something went wrong on the server. Please try again later.';
  }
  if (status == 429) return 'Too many attempts. Please wait and try again.';
  final errors = body['errors'];
  if (errors is Map && errors.isNotEmpty) {
    return errors.values
        .expand((e) => e is List ? e.map((x) => '$x') : ['$e'])
        .join(' ');
  }
  return body['message']?.toString() ?? 'Something went wrong.';
}

/// Same input look as the login card.
ThemeData _cardInputTheme(BuildContext context) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return Theme.of(context).copyWith(
    colorScheme: ColorScheme.fromSeed(seedColor: _primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFAFBFE),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: _body(size: 14, color: _muted),
      floatingLabelStyle: _body(size: 14, color: _primary),
      errorStyle: _body(size: 12.5, color: _errorFg),
      prefixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused) ? _primary : _muted,
      ),
      border: border(_border),
      enabledBorder: border(_border),
      focusedBorder: border(_primary, 2),
      errorBorder: border(_errorFg),
      focusedErrorBorder: border(_errorFg, 2),
    ),
  );
}

class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.email});
  final String email;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  static const _labels = ['Email', 'Code', 'New password'];

  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();

  int _step = 0; // 0 email, 1 code, 2 new password
  bool _busy = false;
  bool _hide = true;
  bool _hideConfirm = true;
  String? _error;
  int _resendIn = 0;
  Timer? _resendTimer;

  // Weak / Medium / Strong label, shown while typing (like register).
  bool _showStrength = false;
  Timer? _strengthTimer;

  void _onPasswordChanged(String value) {
    _strengthTimer?.cancel();
    setState(() => _showStrength = value.isNotEmpty);
    if (value.isEmpty) return;
    _strengthTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showStrength = false);
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _strengthTimer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _go(int step) => setState(() {
    _step = step;
    _error = null;
  });

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  void _onPrimary() {
    switch (_step) {
      case 0:
        _sendCode();
      case 1:
        if (RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) {
          _go(2);
        } else {
          setState(() => _error = 'Enter the 6-digit code from your email.');
        }
      default:
        _reset();
    }
  }

  /// Step 1 (also "Resend code"): POST /api/forgot-password.
  Future<void> _sendCode() async {
    if (_busy) return;
    setState(() => _error = null);
    if (_step == 0 && !_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      final (status, body) = await _postJson('forgot-password', {
        'email': _email.text.trim(),
      });
      if (!mounted) return;
      if (status == 200) {
        setState(() {
          _busy = false;
          _step = 1;
          _code.clear();
        });
        _startCooldown();
        return;
      }
      setState(() {
        _busy = false;
        _error = _apiError(status, body);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Cannot reach the server. Check your internet.';
        });
      }
    }
  }

  /// Step 3: POST /api/reset-password (checks the code too).
  Future<void> _reset() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      final (status, body) = await _postJson('reset-password', {
        'email': _email.text.trim(),
        'code': _code.text.trim(),
        'password': _password.text,
        'password_confirmation': _confirm.text,
      });
      if (!mounted) return;
      if (status == 200 && body['success'] == true) {
        Navigator.pop(context, _email.text.trim());
        return;
      }
      // A wrong or expired code is only found out here: go back to it.
      setState(() {
        _busy = false;
        if (status == 400) {
          _step = 1;
          _code.clear();
        }
        _error = _apiError(status, body);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Cannot reach the server. Check your internet.';
        });
      }
    }
  }

  (String, String) get _heading => switch (_step) {
    0 => (
      'Forgot password',
      'Enter your account email. We will send you a 6-digit reset code.',
    ),
    1 => (
      'Check your email',
      'If an account exists for ${_email.text.trim()}, we sent a code to it.',
    ),
    _ => ('Set a new password', 'Use at least 8 characters.'),
  };

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = _heading;

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Theme(
            data: _cardInputTheme(context),
            child: Form(
              key: _formKey,
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StepProgress(current: _step, labels: _labels),
                    const SizedBox(height: 22),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: _display(size: 24, letterSpacing: -0.6),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: _body(size: 14, color: _muted, height: 1.55),
                    ),
                    const SizedBox(height: 20),
                    if (_error != null) _errorBanner(_error!),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(a),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(_step),
                        child: _stepContent(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorBanner(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _errorBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _errorFg.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded, size: 20, color: _errorFg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: _body(size: 14, color: _errorFg, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Left: Cancel or Back (outlined). Right: the step's action (gradient).
  Widget _buttons(String label) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _step == 0 ? Navigator.pop(context) : _go(_step - 1),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: _body(size: 15, weight: FontWeight.w600),
              ),
              child: Text(_step == 0 ? 'Cancel' : 'Back'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: _GradientButton(
            label: label,
            loading: _busy,
            onPressed: _onPrimary,
          ),
        ),
      ],
    );
  }

  Widget _eye(bool hidden, VoidCallback onTap) => IconButton(
    tooltip: hidden ? 'Show password' : 'Hide password',
    icon: Icon(
      hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
    ),
    onPressed: onTap,
  );

  Widget _stepContent() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              enabled: !_busy,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              style: _body(size: 14, color: _ink),
              onFieldSubmitted: (_) => _sendCode(),
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return 'Enter your email';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            _buttons('Send code'),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _OtpBoxes(
              controller: _code,
              enabled: !_busy,
              hasError: _error != null,
              onCompleted: () => _go(2),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Didn't get the code?",
                  style: _body(size: 13.5, color: _muted),
                ),
                TextButton(
                  onPressed: (_resendIn > 0 || _busy) ? null : _sendCode,
                  style: TextButton.styleFrom(
                    foregroundColor: _primary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 36),
                    textStyle: _body(size: 13.5, weight: FontWeight.w600),
                  ),
                  child: Text(
                    _resendIn > 0 ? 'Resend in ${_resendIn}s' : 'Resend code',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buttons('Next'),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _password,
              enabled: !_busy,
              autofocus: true,
              obscureText: _hide,
              autofillHints: const [AutofillHints.newPassword],
              style: _body(size: 14, color: _ink),
              onChanged: _onPasswordChanged,
              onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
              decoration: InputDecoration(
                labelText: 'New password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Builder(
                      builder: (context) {
                        final strength = _showStrength
                            ? _passwordStrength(_password.text)
                            : null;
                        return AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: strength == null
                              ? const SizedBox.shrink(key: ValueKey('none'))
                              : Text(
                                  strength.label,
                                  key: ValueKey(strength.label),
                                  style: _body(
                                    size: 12.5,
                                    weight: FontWeight.w600,
                                    color: strength.color,
                                  ),
                                ),
                        );
                      },
                    ),
                    _eye(_hide, () => setState(() => _hide = !_hide)),
                  ],
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Enter a new password';
                if (v.length < 8) return 'Use at least 8 characters';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              focusNode: _confirmFocus,
              enabled: !_busy,
              obscureText: _hideConfirm,
              autofillHints: const [AutofillHints.newPassword],
              style: _body(size: 14, color: _ink),
              onFieldSubmitted: (_) => _reset(),
              decoration: InputDecoration(
                labelText: 'Confirm new password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: _eye(
                  _hideConfirm,
                  () => setState(() => _hideConfirm = !_hideConfirm),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Confirm your new password';
                if (v != _password.text) return 'Passwords do not match';
                return null;
              },
            ),
            const SizedBox(height: 20),
            _buttons('Reset password'),
          ],
        );
    }
  }
}
