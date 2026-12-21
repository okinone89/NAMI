# Run NAMI with Docker

Use Docker with Linux containers and Docker Compose v2 or later. Run commands from the repository root. The first build downloads the SDK, npm and NuGet packages, and CI browser dependencies. You can keep using the [native launchers](../README.md#native-installation) independently.

## Develop with hot reload

Run `./run --docker-dev` or `.\run.ps1 -DockerDev`. The equivalent command is

```sh
docker compose -f compose.dev.yaml up
```

Wait for Vite and the API to start, then open [the workspace](http://127.0.0.1:5173). Vite proxies `/api` and `/health` to the internal API. The only host port is 5173. Both watchers poll the mounted source directories. Edit files on the host. Restart Compose after changing package dependencies.

Ctrl+C stops the services. Run `docker compose -f compose.dev.yaml down` to remove the containers. The `nami-dev` project keeps SQLite data and dependency caches in its own volumes. Development, deployment and native installations each start with a separate database.

## Run disposable CI

| Scope | macOS or Linux | Windows PowerShell |
| --- | --- | --- |
| Everything | `./run --ci` | `.\run.ps1 -CI` |
| Lint, typecheck and bundle | `./run --ci frontend` | `.\run.ps1 -CI -Suite frontend` |
| .NET builds and Python integration tests | `./run --ci backend` | `.\run.ps1 -CI -Suite backend` |
| Chromium desktop, phone and transfers | `./run --ci browser` | `.\run.ps1 -CI -Suite browser` |
| Published image readiness and HTML | `./run --ci smoke` | `.\run.ps1 -CI -Suite smoke` |

Each invocation builds from the current working tree, starts the production image and a non-root test runner on a private Compose network and publishes no ports. The full pipeline stops on failure. The API suite builds both test hosts and discovers all Python tests. The browser suite runs against the compiled UI on SQLite and PostgreSQL, then runs the package transfer spec with fresh databases in each direction. PostgreSQL clusters use temporary Unix sockets inside the test container.

Check the exit code and `artifacts/nami-ci-*/ci.log`. Failed browser tests also retain screenshots and traces. The launcher tears down the unique project, including volumes and local image tags, on exit. Docker retains reusable build cache. If the host shuts down abruptly, identify the exact project with `docker compose ls -a` and run `docker compose -p PROJECT -f compose.ci.yaml down --volumes --rmi local` with that CI project name.

GitHub Actions runs only through **Actions → NAMI CI → Run workflow**. It invokes `./run --ci` and retains uploaded reports for seven days. Pushes and pull requests do not schedule work. A manual run requires available hosted runner capacity and may consume credits. Local runs use no GitHub Actions minutes.

## Deploy with SQLite

```sh
docker compose up -d --build
docker compose logs -f nami
```

After startup, check `curl http://127.0.0.1:5080/health` for `{"status":"ready"}`. The application runs as a non-root user and serves both the UI and API. Follow the [nginx setup](user-guide/06-installation-and-maintenance.md#publish-nami-with-nginx) starting with DNS and certificates. Replace the native launcher step with the Compose command above. Keep the HTTP listener on loopback and access the app through the proxy's HTTPS URL. Set the editor password before granting users access. Keep one application instance because sessions are in memory.

The `nami` project stores SQLite in the `data` volume at `/app/data/nami.db`. To back up, stop writes and copy the whole directory to a new, protected location outside the checkout.

```sh
docker compose stop nami
docker compose cp nami:/app/data ./nami-backup
docker compose start nami
```

Move the backup off the server. Run `docker compose down` to remove containers while retaining data. **Do not use `down -v` on a deployment.** Before upgrading, take a backup, check out the desired release, rerun `docker compose up -d --build` and verify readiness and a saved plan. Startup applies migrations. Reverting an image may require restoring the matching database.

To reset the shared password, restrict access, stop the service and run `docker compose run --rm nami --reset-editor-password`. Restart and complete setup before reopening access.

## Deploy with PostgreSQL

Copy `.env.example` to `.env` and set two different random hex strings (for example, run `openssl rand -hex 32` twice). Restrict access to this file and the Docker daemon. The PostgreSQL administrator uses `POSTGRES_PASSWORD`. The application uses the separate `nami` role with `NAMI_PASSWORD`. These values initialize an empty PostgreSQL volume. Editing the file later does not rotate database passwords.

```sh
docker compose -f compose.yaml -f compose.postgres.yaml up -d --build
docker compose -f compose.yaml -f compose.postgres.yaml logs -f nami
```

Use **both files** for all subsequent Compose operations, including upgrades, password reset and shutdown. The shortcut launchers for deployment use SQLite. PostgreSQL 18 stores its cluster in the `postgres` volume and publishes no host port. Back up with `pg_dump` and verify restores as described in the [maintenance guide](user-guide/06-installation-and-maintenance.md). Changing providers opens a separate database. Transfer existing plans with JSON packages.
