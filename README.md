# Donut: A Sustainable Campus Second-Hand Marketplace Platform

Donut is a campus-oriented second-hand marketplace prototype for TAR UMT students. Students can browse and create listings, submit purchase requests, exchange reusable items, and communicate with other users. An administrator uses a separate web portal to manage accounts and monitor marketplace activity.

## Main functions

- Institutional email registration and verification.
- Listings with photos, categories, condition and suggested prices.
- Purchase requests, seller decisions, status tracking and history.
- Blind Donut Exchange, matching and participant confirmation.
- Messaging, notifications, support requests and administrator moderation.

## Technology and requirements

- Flutter and Dart (the project requires Dart SDK `^3.13.3`); Flutter supports the student application and admin portal.
- Java 21, Maven and Spring Boot for the backend.
- MySQL 8.4 for the database.
- For iOS development: macOS, Xcode and an available iOS simulator; a web browser is needed for the admin portal.

This repository contains the application source, backend, database schema, assets, tests and platform project files. It does not include a database containing user records, local verification messages, credentials, or generated build files.

## 1. Prepare the database

Start MySQL and create an empty database called `donut`:

```sh
mysql -u root -p -e 'CREATE DATABASE IF NOT EXISTS donut CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;'
```

The backend reads `backend/src/main/resources/schema.sql` on startup and creates the required tables in the configured database. Use a MySQL account with appropriate access to the `donut` database. The default connection is `jdbc:mysql://127.0.0.1:3306/donut`; it can be changed using `DONUT_DB_URL`.

## 2. Configure and start the backend

In a terminal, go to the `backend` directory. Set the database credentials for your own local environment. The following macOS/zsh example reads the password without displaying or recording it in the command history:

```sh
cd backend
export DONUT_DB_URL='jdbc:mysql://127.0.0.1:3306/donut'
read 'DONUT_DB_USER?MySQL username: '
read -rs 'DONUT_DB_PASSWORD?MySQL password: '; echo
export DONUT_DB_USER DONUT_DB_PASSWORD
```

For local development, verification messages can be written to an outbox instead of being sent by email:

```sh
export DONUT_DEV_OUTBOX="$PWD/../.local/outbox"
```

The outbox contains private verification messages and must not be uploaded. If email delivery is required, configure `DONUT_SMTP_HOST`, `DONUT_SMTP_PORT`, `DONUT_MAIL_FROM` and `DONUT_MAIL_PASSWORD` using your own mail service; never commit real mail credentials.

To create an initial administrator account, set `DONUT_ADMIN_EMAIL` and `DONUT_ADMIN_PASSWORD` before starting the backend. Use a password of at least 12 characters. The application does not overwrite an existing administrator account with the same email.

```sh
read 'DONUT_ADMIN_EMAIL?Administrator email: '
read -rs 'DONUT_ADMIN_PASSWORD?Administrator password: '; echo
export DONUT_ADMIN_EMAIL DONUT_ADMIN_PASSWORD
mvn spring-boot:run
```

If an administrator account is not needed for a particular run, leave both administrator variables unset. The backend listens on `127.0.0.1:8080` by default. Keep this terminal open while using the application.

## 3. Run the student application

In a new terminal at the repository root:

```sh
flutter pub get
flutter devices
flutter run -d <device-id>
```

Replace `<device-id>` with an available simulator or device shown by `flutter devices`. The client defaults to `http://127.0.0.1:8080/api` for iOS and `http://10.0.2.2:8080/api` for Android. For a device or deployment where the API is hosted elsewhere, configure an address reachable from that device:

```sh
flutter run -d <device-id> --dart-define=DONUT_API_URL=http://<backend-host>:8080/api
```

Backend binding and network settings must also permit the device to connect; review those settings before changing them.

## 4. Run the admin portal

With the database and backend running, start the web portal from the repository root:

```sh
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8090 -t lib/admin_web.dart
```

Open `http://127.0.0.1:8090` in a browser and sign in using the administrator account configured for your own environment.

## 5. Run the automated tests

From the repository root:

```sh
flutter test
```

The report records an initial run of 85 Flutter widget and unit cases: 83 passed and two failed before their final assertions. The two failures also occurred during a targeted retest; those results describe the recorded run and may differ after future changes. These tests use controlled fixtures and mocked services and do not establish complete live-service or user-acceptance validation.

## Security and data

Do not commit `.local/`, database files, local email outboxes, passwords, keys, access tokens or production datasets. Configuration examples must use placeholders. If a credential has already been shared or uploaded, replace it through the relevant service before using the account again.
