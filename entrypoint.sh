#!/bin/bash
# Serwer Minecraft na Leaf (fork Papera) w kontenerze Pterodactyla.
# Dziala jako uid 988, root FS tylko do odczytu: wszystko w /home/container.
set -u

cd /home/container || exit 1
export HOME=/home/container

MC_VERSION="${MC_VERSION:-latest}"
LEAF_AUTO_UPDATE="${LEAF_AUTO_UPDATE:-1}"
JAVA_VERSION="${JAVA_VERSION:-auto}"
MEMORY_PERCENT="${MEMORY_PERCENT:-85}"
JVM_EXTRA_ARGS="${JVM_EXTRA_ARGS:-}"
SERVER_MEMORY="${SERVER_MEMORY:-0}"
SERVER_PORT="${SERVER_PORT:-25565}"
TZ="${TZ:-Europe/Warsaw}"
export TZ

JAR=server.jar
MARK=.leaf-build
REPO=Winds-Studio/Leaf
mkdir -p tmp logs

log() { echo "[LEAF] $*"; }

# ---- pobranie / aktualizacja Leafa z GitHub Releases (z weryfikacja SHA-256) ----
gh_api() {
  local url="$1" auth=()
  [ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
  curl -fsSL --retry 3 --retry-delay 2 -m 30 -H 'Accept: application/vnd.github+json' "${auth[@]}" "$url"
}

update_leaf() {
  local api json name url digest cur
  if [ "$MC_VERSION" = latest ]; then api="https://api.github.com/repos/$REPO/releases/latest"
  else api="https://api.github.com/repos/$REPO/releases/tags/ver-$MC_VERSION"; fi
  if ! json=$(gh_api "$api"); then
    if [ -f "$JAR" ]; then log "UWAGA: nie udalo sie sprawdzic nowej wersji (GitHub API), uzywam istniejacego $JAR"; return 0; fi
    log "BLAD: nie znaleziono wydania Leaf dla wersji '$MC_VERSION' (sprawdz MC_VERSION; dostepne: 1.21.8, 1.21.11, 26.1.2, 26.2, 26.3, latest)"; return 1
  fi
  name=$(jq -r '[.assets[]|select(.name|test("^leaf-.*\\.jar$"))][0].name // empty' <<<"$json")
  url=$(jq -r '[.assets[]|select(.name|test("^leaf-.*\\.jar$"))][0].browser_download_url // empty' <<<"$json")
  digest=$(jq -r '[.assets[]|select(.name|test("^leaf-.*\\.jar$"))][0].digest // empty' <<<"$json" | sed 's/^sha256://')
  [ -n "$name" ] && [ -n "$url" ] || { log "BLAD: wydanie nie zawiera pliku leaf-*.jar"; return 1; }
  cur=$(cat "$MARK" 2>/dev/null || true)
  if [ -f "$JAR" ] && [ "$cur" = "$name" ]; then log "Leaf aktualny: $name"; return 0; fi
  if [ -f "$JAR" ] && [ "$LEAF_AUTO_UPDATE" != 1 ] && [ -n "$cur" ]; then
    log "Dostepny nowszy build ($name), ale LEAF_AUTO_UPDATE=0: zostaje $cur"; return 0
  fi
  log "pobieranie $name..."
  curl -fsSL --retry 3 --retry-delay 3 -o "tmp/$name" "$url" || { log "BLAD: pobieranie $name nie powiodlo sie"; rm -f "tmp/$name"; [ -f "$JAR" ] && return 0; return 1; }
  if [ -n "$digest" ]; then
    local got; got=$(sha256sum "tmp/$name" | cut -d' ' -f1)
    if [ "$got" != "$digest" ]; then log "BLAD: suma SHA-256 sie nie zgadza ($name)"; rm -f "tmp/$name"; [ -f "$JAR" ] && return 0; return 1; fi
    log "SHA-256 zgodna"
  else
    log "UWAGA: GitHub nie podal sumy SHA-256 dla tego pliku, pomijam weryfikacje"
  fi
  [ -f "$JAR" ] && cp -f "$JAR" "$JAR.prev"
  mv -f "tmp/$name" "$JAR"; echo "$name" > "$MARK"
  log "zainstalowano $name (poprzednia wersja: $JAR.prev)"
}

update_leaf || exit 1

# ---- wersja Minecrafta z nazwy pliku -> wybor Javy ----
BUILD=$(cat "$MARK" 2>/dev/null || echo "")
MCV=$(sed -E 's/^leaf-([0-9]+(\.[0-9]+)*)-[0-9]+\.jar$/\1/' <<<"$BUILD")
MAJOR=$(cut -d. -f1 <<<"${MCV:-0}")
if [ "$JAVA_VERSION" = auto ]; then
  if [ "${MAJOR:-0}" -ge 26 ] 2>/dev/null; then JAVA_VERSION=25; else JAVA_VERSION=21; fi
fi
case "$JAVA_VERSION" in 21|25) ;; *) log "BLAD: JAVA_VERSION musi byc auto, 21 lub 25"; exit 1 ;; esac
export JAVA_HOME="/opt/java/$JAVA_VERSION"; export PATH="$JAVA_HOME/bin:$PATH"
log "Leaf: ${BUILD:-?} (Minecraft ${MCV:-?}), Java $JAVA_VERSION ($(java -version 2>&1 | head -1))"
if [ "${MAJOR:-0}" -ge 26 ] 2>/dev/null && [ "$JAVA_VERSION" -lt 25 ]; then log "BLAD: Minecraft 26.x wymaga Javy 25"; exit 1; fi

# ---- pamiec: % limitu kontenera (reszta na stos poza hepem, GC, natywne) ----
if [ "$SERVER_MEMORY" -gt 0 ] 2>/dev/null; then
  XMX=$(( SERVER_MEMORY * MEMORY_PERCENT / 100 ))
else
  XMX=2048; log "UWAGA: serwer bez limitu pamieci w panelu, ustawiam heap ${XMX}M"
fi
# zapas na pamiec poza hepem (metaspace, stosy watkow, natywne): min. 512 MB od limitu kontenera
if [ "$SERVER_MEMORY" -gt 0 ] 2>/dev/null && [ "$XMX" -gt $(( SERVER_MEMORY - 512 )) ]; then XMX=$(( SERVER_MEMORY - 512 )); fi
[ "$XMX" -lt 512 ] && XMX=512

AIKAR=(-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions
  -XX:+DisableExplicitGC -XX:G1NewSizePercent=30 -XX:G1MaxNewSizePercent=40 -XX:G1HeapRegionSize=8M
  -XX:G1ReservePercent=20 -XX:G1HeapWastePercent=5 -XX:G1MixedGCCountTarget=4
  -XX:InitiatingHeapOccupancyPercent=15 -XX:G1MixedGCLiveThresholdPercent=90
  -XX:G1RSetUpdatingPauseTimePercent=5 -XX:SurvivorRatio=32 -XX:+PerfDisableSharedMem
  -XX:MaxTenuringThreshold=1 -Dusing.aikars.flags=https://mcflags.emc.gs -Daikars.new.flags=true)
VEC=()
if java --list-modules 2>/dev/null | grep -q '^jdk.incubator.vector'; then VEC=(--add-modules=jdk.incubator.vector); fi

# Wings ustawia server-port w server.properties wg konfiguracji egga; przy pierwszym starcie
# zapewniamy poprawny port, zeby serwer nie wstal na 25565.
if [ ! -f server.properties ]; then
  { echo "server-port=$SERVER_PORT"; echo "query.port=$SERVER_PORT"; } > server.properties
fi

log "start: heap ${XMX}M, port ${SERVER_PORT}"
# shellcheck disable=SC2086
exec java -Xms${XMX}M -Xmx${XMX}M "${AIKAR[@]}" "${VEC[@]}" \
  -Dfile.encoding=UTF-8 -Djava.io.tmpdir=/home/container/tmp -Dio.netty.native.workdir=/home/container/tmp \
  -Dterminal.jline=false -Dterminal.ansi=true $JVM_EXTRA_ARGS \
  -jar "$JAR" --nogui
