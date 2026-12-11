FROM ubuntu:26.04

# curl, plus the CA certificates it needs to talk https
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

CMD ["echo", "Hello from my custom image!"]
