FROM debian:trixie-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends bash cowsay fortune-mod fortunes-min netcat-openbsd tini \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin wisecow

# cowsay and fortune are installed in /usr/games
ENV PATH="/usr/games:${PATH}"

COPY --chmod=0755 wisecow.sh /app/wisecow.sh

# The app creates a named pipe in its working directory, so it must be writable
RUN install -d -o 10001 -g 10001 /run/wisecow
WORKDIR /run/wisecow

USER 10001
EXPOSE 4499
# -g forwards SIGTERM to the whole process group for a fast, clean shutdown
ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/app/wisecow.sh"]
