FROM ghcr.io/cirruslabs/flutter:3.29.1 AS build
WORKDIR /app
COPY . .
RUN flutter pub get --enforce-lockfile && flutter build web --release --no-web-resources-cdn

FROM dart:3.7.2
RUN apt-get update && apt-get install -y --no-install-recommends libsqlite3-0 && rm -rf /var/lib/apt/lists/*
WORKDIR /app/server
COPY server/pubspec.* ./
RUN dart pub get --enforce-lockfile
COPY server/bin ./bin
COPY server/lib ./lib
COPY server/migrations ./migrations
COPY --from=build /app/build/web /app/build/web
ENV PORT=8080 DATABASE_PATH=/data/seven_threads.sqlite
EXPOSE 8080
VOLUME ["/data"]
CMD ["dart", "run", "bin/server.dart"]
