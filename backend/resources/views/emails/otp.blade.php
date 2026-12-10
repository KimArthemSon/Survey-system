<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; background-color: #f0f4f8; font-family: Arial, Helvetica, sans-serif;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color: #f0f4f8; padding: 40px 0;">
        <tr>
            <td align="center">
                <!-- Main Card Container -->
                <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width: 600px; background-color: #ffffff; border-radius: 8px; overflow: hidden; box-shadow: 0 4px 6px rgba(0,0,0,0.05);">
                    
                    <!-- Header -->
                    <tr>
                        <td style="background-color: #2563eb; padding: 30px; text-align: center;">
                            <h1 style="color: #ffffff; margin: 0; font-size: 24px; font-weight: bold; letter-spacing: 1px;">Survey System</h1>
                        </td>
                    </tr>
                    
                    <!-- Body Content -->
                    <tr>
                        <td style="padding: 40px 30px;">
                            <h2 style="color: #1e293b; margin-top: 0; font-size: 22px;">
                                @if($purpose === 'registration')
                                    Verify Your Email Address
                                @else
                                    Password Reset Request
                                @endif
                            </h2>
                            
                            <p style="color: #475569; font-size: 16px; line-height: 1.6;">
                                Hello,
                            </p>
                            <p style="color: #475569; font-size: 16px; line-height: 1.6;">
                                @if($purpose === 'registration')
                                    Thank you for registering! Please use the verification code below to complete your account setup.
                                @else
                                    We received a request to reset your password. Please use the code below to proceed. If you did not make this request, please ignore this email.
                                @endif
                            </p>
                            
                            <!-- OTP Code Box -->
                            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin: 30px 0;">
                                <tr>
                                    <td align="center">
                                        <div style="background-color: #eff6ff; border: 2px dashed #2563eb; border-radius: 8px; padding: 20px 40px; display: inline-block;">
                                            <span style="font-size: 36px; font-weight: bold; color: #2563eb; letter-spacing: 8px;">{{ $otp }}</span>
                                        </div>
                                    </td>
                                </tr>
                            </table>

                            <p style="color: #64748b; font-size: 14px; text-align: center; margin-bottom: 0;">
                                This code will expire in <strong style="color: #2563eb;">15 minutes</strong>.
                            </p>
                        </td>
                    </tr>
                    
                    <!-- Footer -->
                    <tr>
                        <td style="background-color: #f8fafc; padding: 20px 30px; text-align: center; border-top: 1px solid #e2e8f0;">
                            <p style="color: #94a3b8; font-size: 12px; margin: 0;">
                                For security reasons, please do not share this code with anyone.
                            </p>
                            <p style="color: #94a3b8; font-size: 12px; margin: 10px 0 0;">
                                &copy; {{ date('Y') }} Survey System. All rights reserved.
                            </p>
                        </td>
                    </tr>
                </table>
            </td>
        </tr>
    </table>
</body>
</html>