#!/bin/bash

# Boots the image and fails if OrcaSlicer does not start and stay up as the normal user,
# also after a crash, a restart and with another PUID on the same /config.
# Usage: tests/smoke.sh <image>

IMAGE="$1"
NAME="orcaslicer-smoke-$$"
trap 'docker rm -f "$NAME" > /dev/null; docker volume rm "$NAME" > /dev/null' EXIT

fail() {
    docker logs --tail 40 "$NAME"
    docker exec "$NAME" tail -n 40 /tmp/orcaslicer-wrapper.log
    echo "FAILED: $1"
    exit 1
}

start() {
    docker run -d --name "$NAME" --shm-size 1g -v "$NAME":/config -e PASSWORD='smoke test' "$@" "$IMAGE" > /dev/null || exit 1
}

# OrcaSlicer renames its process, so search the command line
app_pid() {
    docker exec "$NAME" pgrep -o -f '^/opt/orcaslicer/bin/orca-slicer'
}

# 1F92 is port 8082, the stream behind the login
stream_port() {
    docker exec "$NAME" cat /proc/net/tcp /proc/net/tcp6 | awk '$4 == "0A" && $2 ~ /:1F92$/ {print $2}'
}

http_status() {
    docker exec "$NAME" curl -sk -o /dev/null -w '%{http_code}' "$@" https://localhost:3001/
}

# Waits until the stream is up and OrcaSlicer runs with a PID other than $2
wait_for_app() {
    PID=""
    for _ in $(seq 120); do
        sleep 1
        PID=$(app_pid) && [ "$PID" != "$2" ] && [ -n "$(stream_port)" ] && break
        PID=""
    done
    [ -n "$PID" ] || fail "OrcaSlicer or the stream did not start ($1)"
    OWNER=$(docker exec "$NAME" ps -o user= -p "$PID")
    [ "$OWNER" = abc ] || fail "OrcaSlicer runs as '$OWNER' instead of abc ($1)"
    # The base image restarts the app when it exits, so compare the PID
    sleep 30
    [ "$(app_pid)" = "$PID" ] || fail "OrcaSlicer did not stay up ($1)"
}

start
wait_for_app "first start"
STARTS=$(docker exec "$NAME" grep -c "wrapper start" /tmp/orcaslicer-wrapper.log)
[ "$STARTS" = 1 ] || fail "OrcaSlicer needed $STARTS starts"

docker exec "$NAME" kill -9 "$PID"
wait_for_app "after a crash" "$PID"

docker restart "$NAME" > /dev/null || fail "docker restart failed"
wait_for_app "after docker restart"

STATUS=$(http_status)
[ "$STATUS" = 401 ] || fail "Expected the desktop to ask for a login, got HTTP $STATUS"
STATUS=$(http_status -u 'abc:smoke test')
[ "$STATUS" = 200 ] || fail "Login failed with HTTP $STATUS"

# 0100007F is 127.0.0.1
[ "$(stream_port)" = "0100007F:1F92" ] || fail "Stream port 8082 must only listen on localhost, got '$(stream_port)'"

docker rm -f "$NAME" > /dev/null
start -e PUID=1234
wait_for_app "with another PUID"

FOREIGN=$(docker exec "$NAME" find /config/.cache /config/.config/OrcaSlicer ! -user abc 2>&1)
[ -z "$FOREIGN" ] || fail "Files the app user cannot change: $FOREIGN"

echo "OK"
