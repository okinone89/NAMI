FROM node:24-bookworm-slim AS frontend
WORKDIR /workspace/frontend
COPY frontend/package*.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS publish
WORKDIR /src
COPY src/Nami.Api/Nami.Api.csproj ./
RUN dotnet restore
COPY src/Nami.Api/ ./
COPY --from=frontend /workspace/frontend/dist/ wwwroot/
RUN dotnet publish -c Release --no-restore -o /publish

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
COPY --from=publish /publish/ ./
RUN mkdir -p data && chown app:app data
USER app
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "Nami.Api.dll"]
