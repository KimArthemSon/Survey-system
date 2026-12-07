# Survey System

A full-stack survey and assessment application built with Laravel (backend) and Flutter (web and mobile frontends).

## 🛠️ Prerequisites

- **PHP 8.5+** (XAMPP is recommended for a local MySQL database)
- **Composer** (PHP package manager)
- **Node.js & NPM** (for Laravel Vite assets)
- **Flutter SDK** (stable channel)
- **Android SDK** (command line tools are enough, required for mobile builds)
- **VS Code** (recommended IDE)

---

## 🚀 Installation & Setup

### 1. Clone the Repository

```bash
git clone https://github.com/KimArthemSon/Survey-system.git
cd Survey-system
```

### 2. Backend Setup (Laravel)

```bash
cd backend

# Install PHP dependencies
composer install

# Install Node dependencies
npm install

# Create the environment file
cp .env.example .env

# Generate the application key
php artisan key:generate
```

**Database configuration**

1. Open XAMPP and start the **MySQL** module (also start **Apache** to use phpMyAdmin).
2. Go to `http://localhost/phpmyadmin` and create a database named `survey_db`.
3. Open `backend/.env` and update the database settings:
   ```env
   DB_CONNECTION=mysql
   DB_HOST=127.0.0.1
   DB_PORT=3306
   DB_DATABASE=survey_db
   DB_USERNAME=root
   DB_PASSWORD=
   ```
4. Run the migrations:
   ```bash
   php artisan migrate
   ```

**Run the backend server**

```bash
php artisan serve
```

The API runs at `http://127.0.0.1:8000`. Keep this terminal open.

To compile Vite assets during development, run this in a second terminal inside `backend/`:

```bash
npm run dev
```

### 3. Frontend Setup (Flutter)

The frontend is split into two Flutter projects: `web/` and `mobile/`. Open a new terminal in the project root.

#### A. Flutter Web

```bash
cd web
flutter pub get
flutter run -d chrome
or
flutter run -d web-server --web-port 8080
```

#### B. Flutter Mobile

Enable USB debugging on your Android phone and connect it by USB.

```bash
cd mobile
flutter pub get

# Check that your phone is detected
flutter devices

# Let the phone reach the backend on your computer
adb reverse tcp:8000 tcp:8000

# Run the app
flutter run
```

---

## 🤝 Contributing

The `main` branch is protected, so do not push to it directly.

1. Get the latest changes: `git checkout main` then `git pull origin main`
2. Create a feature branch: `git checkout -b feature/your-feature-name`
3. Commit your work: `git add .` then `git commit -m "Describe your change"`
4. Push the branch: `git push -u origin feature/your-feature-name`
5. Open a **Pull Request** on GitHub for review.
