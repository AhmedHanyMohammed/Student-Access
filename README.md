# Student Access | EventPass

**Student Access (EventPass)** is a campus event registration and entry-check-in platform. Students browse events and receive QR passes in the Flutter app. Administrators manage events and attendees through the app or the web portal, and validate passes at the entrance.

The project includes a **Flutter mobile app**, an **ASP.NET Core 10 backend and REST API**, and a **Razor-based administration portal**. The deployed backend and portal use **Neon PostgreSQL**. The Flutter app is configured to connect to the deployed backend.

Deployment and testing: The backend, REST API, and administration portal are containerized and deployed on Render with Neon PostgreSQL, using environment variables for database and JWT configuration. The Flutter app can connect to either the deployed service or a local backend. Testing includes Flutter unit and widget tests, along with end-to-end integration tests covering multi-role workflows such as account registration, event management, QR pass generation, and check-in against an isolated development database.

- **Admin portal:** [student-access-b0j9.onrender.com/Portal](https://student-access-b0j9.onrender.com/Portal)
- **API documentation:** [student-access-b0j9.onrender.com/swagger](https://student-access-b0j9.onrender.com/swagger)
- **API base URL:** `https://student-access-b0j9.onrender.com`

## Architecture overview

The mobile app communicates with the backend over HTTPS using JWT bearer tokens. The browser portal is served by that same backend and uses cookie-based sessions. Both use Entity Framework Core to access the hosted Neon PostgreSQL database.

```mermaid
flowchart TB
    App["Flutter Mobile App<br/>Students · Event Admins · Gate Check-in"]
    API["Mobile REST API<br/>/api/auth · /api/events<br/>/api/registrations · /api/scanner"]
    Portal["Admin Web Portal<br/>/Portal · Razor / MVC"]
    Backend["ASP.NET Core 10 Backend"]
    EF["Entity Framework Core"]
    Neon[("Neon PostgreSQL<br/>Deployed database")]
    Local[("Local PostgreSQL<br/>Optional development database")]

    App -->|"HTTPS · JWT"| API
    API --> Backend
    Portal -->|"HTTPS · Cookie session"| Backend
    Backend --> EF
    EF --> Neon
    EF -. "Local development configuration" .-> Local
```

## Features

### Flutter app

- Student registration and sign-in.
- Browse active events and view event details.
- Register for an event and receive a unique QR pass.
- View pass and check-in status in the app.
- Admin event creation, editing, attendee management, and category-scoped event views.
- Gate scanner with live camera scanning and manual token entry.

Pass information is retrieved from the backend; the app does not provide offline pass storage. Camera scanning requires camera access on the device. Manual entry is available as a fallback.

### Admin web portal

The portal is available at [`/Portal`](https://student-access-b0j9.onrender.com/Portal) and provides:

- Dashboard metrics for events, registrations, and check-ins.
- Event and attendee management.
- Category management.
- Administrator account management.
- Category-scoped access for category administrators.

The portal uses cookie-based authentication. Mobile API requests use JWT bearer tokens.

### Roles and access

- **Student:** browse events, register, and view personal passes.
- **Category Admin:** manage events and attendees within the assigned category and scan passes.
- **SuperAdmin:** manage categories and administrators and view the global dashboard.

The scanner API currently requires the `Admin` role; a `SuperAdmin` JWT alone does not satisfy its role check.

## Project structure

```text
Student-Access/
├── Backend/
│   ├── docker-compose.yml            # Optional local PostgreSQL service
│   ├── StudentAccess.slnx
│   └── StudentAccess/
│       ├── Controllers/
│       │   ├── AuthController.cs     # Registration and login API
│       │   ├── EventsController.cs   # Event API
│       │   ├── RegistrationsController.cs
│       │   ├── ScannerController.cs  # QR pass validation
│       │   ├── CategoriesController.cs
│       │   └── PortalController.cs   # Browser portal workflows
│       ├── Data/
│       │   ├── AppDbContext.cs       # EF Core entities and relationships
│       │   └── DbInitializer.cs      # Startup schema setup and sample data
│       ├── Dtos/                     # API request and response types
│       ├── Models/                   # Users, events, categories, passes, scan logs
│       ├── Services/                 # Authentication and event/check-in logic
│       ├── Views/Portal/             # Razor portal pages
│       ├── wwwroot/                  # Portal CSS, JavaScript, and libraries
│       ├── Program.cs                # Configuration and middleware
│       └── StudentAccess.csproj
├── Frontend/
│   ├── lib/
│   │   ├── Models/                   # Event, user, pass, and scan-result models
│   │   ├── Screens/                  # Student, admin, pass, and scanner screens
│   │   ├── Services/                 # API, authentication, and scanner clients
│   │   ├── Widgets/                  # Shared form and scan-result widgets
│   │   └── main.dart
│   ├── test/                         # Unit, model, validator, and widget tests
│   ├── integration_test/             # Multi-role end-to-end app flow
│   ├── android/, ios/, web/, ...     # Flutter platform runners
│   └── pubspec.yaml
├── Dockerfile                        # Backend container image
└── swagger.html                      # Standalone API documentation page
```

## Technology

| Area | Technology |
| --- | --- |
| Mobile client | Flutter / Dart |
| Backend and web portal | ASP.NET Core 10, Razor / MVC |
| API authentication | JWT bearer tokens |
| Portal authentication | Cookie sessions |
| Data access | Entity Framework Core |
| Deployed database | Neon PostgreSQL |
| Local database option | PostgreSQL via Docker Compose |
| API documentation | Swagger / OpenAPI |

## Deployment

The backend, REST API, and portal are deployed together as one ASP.NET Core application. The deployed backend uses Neon PostgreSQL; its connection string is configured in the hosting environment and is intentionally not stored in this repository.

The Flutter app's default backend URL is configured in [`Frontend/lib/Services/api_config.dart`](Frontend/lib/Services/api_config.dart). A different server URL can be set in the app's server settings or changed for a client build.

The root [`Dockerfile`](Dockerfile) builds the backend and portal, not the Flutter client. Build it from the repository root:

```bash
docker build -t student-access .
```

For a hosted backend, configure these environment variables in the hosting provider:

- `ConnectionStrings__DefaultConnection` — Neon PostgreSQL connection string.
- `Jwt__Key` — strong, unique signing key stored as a secret.
- `Jwt__Issuer` and `Jwt__Audience` — values matching the token configuration.
- `PORT` — supplied by platforms such as Render.

Do not commit database credentials or signing keys. The repository includes development seed accounts; replace or remove those before using a shared or production database.

## Run locally

### Start a local PostgreSQL database (optional)

From the repository root:

```bash
docker compose -f Backend/docker-compose.yml up -d postgres
```

The Compose file starts PostgreSQL only. Its credentials are for local development and must not be reused in production.

### Run the backend

Configure the database connection and a JWT signing key, then start the backend:

```bash
export ConnectionStrings__DefaultConnection='Host=localhost;Port=5432;Database=eventpass;Username=postgres;Password=password123'
export Jwt__Key='<a-strong-local-development-key>'

cd Backend/StudentAccess
dotnet run --launch-profile http
```

The local HTTP profile listens at `http://localhost:5184`.

- Portal: `http://localhost:5184/Portal`
- Swagger UI: `http://localhost:5184/swagger`

The backend is configured to use PostgreSQL through Npgsql. Although the project references the SQLite provider, SQLite is not configured as a runtime fallback. On startup, the backend ensures the database schema exists and seeds sample categories, events, and administrator accounts; this is startup initialization, not a versioned EF Core migrations workflow.

### Run the Flutter app

In another terminal:

```bash
cd Frontend
flutter pub get
flutter run
```

To use the local backend, sign in, open the server settings on the event list, and enter a reachable base URL. For example, use `http://10.0.2.2:5184` from the Android emulator, or your computer's LAN address from a physical device. Use **Reset Default** to return to the configured production URL.

## Tests

The repository includes Flutter unit and widget tests, plus a multi-role integration test that exercises the app against a running backend.

Run the Flutter unit and widget tests:

```bash
cd Frontend
flutter test
```

Run the integration flow on a connected device or emulator with the backend available:

```bash
flutter test integration_test/app_e2e_test.dart
```

The integration flow creates users, events, and registrations and performs check-ins. Run it only against an isolated development database, never against production data. Seeded development account details are defined in [`DbInitializer.cs`](Backend/StudentAccess/Data/DbInitializer.cs).

## API overview

| Route | Purpose | Access |
| --- | --- | --- |
| `POST /api/auth/register` | Create a student account | Public |
| `POST /api/auth/login` | Sign in and receive a JWT | Public |
| `GET /api/events` | Browse active events | Public |
| `GET /api/events/{id}` | View event details | Public |
| `GET /api/categories` | Browse active categories | Public |
| `POST /api/registrations` | Register for an event | JWT |
| `GET /api/registrations/my` | List the signed-in user's registrations | JWT |
| `GET /api/registrations/my-pass` | Retrieve a pass | JWT |
| `POST /api/scanner/scan` | Validate a pass and record a check-in | Admin JWT |
| `/Portal` | Browser-based administration | Portal cookie |

See the deployed [Swagger UI](https://student-access-b0j9.onrender.com/swagger) for request/response schemas and the complete API documentation.
