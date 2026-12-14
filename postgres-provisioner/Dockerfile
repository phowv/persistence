FROM alpine:latest

RUN apk add --no-cache postgresql-client bash

WORKDIR /postgres-init
COPY . .
RUN chmod +x start.sh

ENTRYPOINT ./start.sh
