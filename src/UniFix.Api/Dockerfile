# syntax=docker/dockerfile:1
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY UniFix.sln ./
COPY src/UniFix.Domain/*.csproj src/UniFix.Domain/
COPY src/UniFix.Contracts/*.csproj src/UniFix.Contracts/
COPY src/UniFix.Application/*.csproj src/UniFix.Application/
COPY src/UniFix.Infrastructure/*.csproj src/UniFix.Infrastructure/
COPY src/UniFix.Api/*.csproj src/UniFix.Api/
RUN dotnet restore src/UniFix.Api/UniFix.Api.csproj

COPY . .
RUN dotnet publish src/UniFix.Api/UniFix.Api.csproj -c Release -o /app

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
COPY --from=build /app ./
COPY db ./db
ENV UNIFIX_DB_SCRIPTS=/app/db
EXPOSE 5080
ENTRYPOINT ["dotnet", "UniFix.Api.dll"]
