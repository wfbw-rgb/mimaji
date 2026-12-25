FROM golang:1.27.5-alpine AS build
WORKDIR /src
COPY main.go ./
COPY public/ public/
RUN mkdir -p /data && chown 10001:10001 /data && chmod 700 /data && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o /mimaji main.go
FROM scratch
LABEL org.opencontainers.image.title="Mimaji" org.opencontainers.image.version="1.0.7"
COPY --from=build /mimaji /mimaji
COPY --from=build --chown=10001:10001 /data /data
ENV DATA_DIR=/data
USER 10001:10001
EXPOSE 8080
VOLUME ["/data"]
ENTRYPOINT ["/mimaji"]
