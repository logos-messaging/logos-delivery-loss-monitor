FROM golang:1.26.11-alpine@sha256:ecb67f987aa1a57794c91d19ade7ae0209f2f0f5496aaef9e6ae85ddf92d02ab AS build

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
ARG VERSION=dev
RUN case "$VERSION" in ""|*[!0-9A-Za-z.+-]*) echo "invalid VERSION: $VERSION" >&2; exit 1 ;; esac
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w -X main.version=${VERSION}" -o /out/lossmon-server ./cmd/lossmon-server

FROM alpine:3.22@sha256:5291449c3df73caf6ed85e649dec1b9e818b39a5d8c871e97afc13e9cd5e8fa8

LABEL source="https://github.com/logos-messaging/logos-delivery-loss-monitor"
LABEL description="lossmon server for Logos Delivery"

RUN adduser -D -u 10001 lossmon
COPY --from=build /out/lossmon-server /usr/local/bin/lossmon-server

USER lossmon
EXPOSE 8080 9102
ENTRYPOINT ["/usr/local/bin/lossmon-server"]
