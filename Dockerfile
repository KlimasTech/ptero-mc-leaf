# Dwa JRE (Temurin 21 i 25) z oficjalnych obrazow, kopiowane na swiezy Ubuntu 24.04.
# Entrypoint sam wybiera Jave pod wersje Minecrafta: 1.20.5-1.21.x = 21, 26.x = 25.
FROM eclipse-temurin:21-jre-noble AS java21
FROM eclipse-temurin:25-jre-noble AS java25

FROM ubuntu:24.04

LABEL org.opencontainers.image.source="https://github.com/KlimasTech/ptero-mc-leaf" \
      org.opencontainers.image.description="Serwer Minecraft na silniku Leaf (fork Papera) dla Pterodactyla, Java 21 i 25" \
      org.opencontainers.image.licenses="MIT" \
      maintainer="kontakt@klimastech.eu.org" \
      net.unraid.docker.icon="https://raw.githubusercontent.com/Winds-Studio/Leaf/ver/26.3/public/image/leaf_logo.png"

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8 HOME=/home/container USER=container

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl jq tzdata procps \
    && rm -rf /var/lib/apt/lists/*

COPY --from=java21 /opt/java/openjdk /opt/java/21
COPY --from=java25 /opt/java/openjdk /opt/java/25

# Wings zawsze startuje kontener jako uid/gid 988, system plikow root tylko do odczytu.
RUN groupadd -g 988 container \
    && useradd -u 988 -g 988 -m -d /home/container -s /bin/bash container \
    && /opt/java/21/bin/java -version 2>&1 | head -1 \
    && /opt/java/25/bin/java -version 2>&1 | head -1

COPY entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh

USER 988:988
WORKDIR /home/container
CMD ["/bin/bash", "/entrypoint.sh"]
