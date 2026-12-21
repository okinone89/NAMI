FROM node:24-bookworm-slim AS node
FROM mcr.microsoft.com/dotnet/sdk:10.0
COPY --from=node /usr/local/ /usr/local/
RUN apt-get update && apt-get install -y --no-install-recommends python3 postgresql curl \
    && ln -s /usr/lib/postgresql/*/bin/initdb /usr/local/bin/initdb \
    && ln -s /usr/lib/postgresql/*/bin/pg_ctl /usr/local/bin/pg_ctl \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /workspace
COPY frontend/package*.json frontend/
ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright CI=true
RUN cd frontend && npm ci && npx playwright install --with-deps chromium --only-shell
RUN mkdir -p src/Nami.Api tests/EditorSessionHost tests/PlanPersistence \
    && chown app:app /workspace frontend frontend/node_modules src/* tests/*
USER app
COPY --chown=app src/Nami.Api/Nami.Api.csproj src/Nami.Api/
COPY --chown=app tests/EditorSessionHost/*.csproj tests/EditorSessionHost/
COPY --chown=app tests/PlanPersistence/*.csproj tests/PlanPersistence/
RUN dotnet restore tests/EditorSessionHost && dotnet restore tests/PlanPersistence
COPY --chown=app src/ src/
COPY --chown=app tests/ tests/
COPY --chown=app frontend/ frontend/
COPY --chown=app docker/ docker/
ENTRYPOINT ["bash", "docker/ci.sh"]
