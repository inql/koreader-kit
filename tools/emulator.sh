#!/bin/sh
# Try the kindle-pw3 deploy on real Kindle firmware in eink-emulator (QEMU).
# Manual tool, not for CI. One-time setup of the emulator: README, "Emulated Kindle".
#   tools/emulator.sh start          boot it without a window (stays in this terminal)
#   tools/emulator.sh push           deploy the current tree with test books, reboot, wait for Home (5 min)
#   tools/emulator.sh shot out.png   screenshot
#   tools/emulator.sh tap X Y        touch, in panel pixels (1072x1448)
#   tools/emulator.sh power          power button: sleep or wake
#   tools/emulator.sh ssh [command]
#   tools/emulator.sh stop
# EINK_EMULATOR: the emulator's checkout (default ~/Projects/eink-emulator).
# EINK_MACHINE: its instance name (default pw3). The kids PIN is 4826.
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
EE=${EINK_EMULATOR:-$HOME/Projects/eink-emulator}
M=${EINK_MACHINE:-pw3}
[ -x "$EE/eink" ] || { echo "No eink-emulator in $EE. See README, Emulated Kindle." >&2; exit 1; }

guest() {
    ssh -i "$EE/build/ssh/id_ed25519" -p 2222 -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 \
        -o ServerAliveInterval=5 -o ServerAliveCountMax=3 root@127.0.0.1 "$@"
}
qmp() { python3 "$EE/scripts/eink-qmp.py" --machine "$M" "$@"; }

wait_home() {
    n=0
    until guest 'ps -e | grep -q KPPMainApp' 2>/dev/null; do
        n=$((n + 1)); [ "$n" -lt 60 ] || { echo "Kindle Home did not start." >&2; exit 1; }
        sleep 4
    done
    sleep 25   # the process is there before the screen is
}

push() {
    cd "$REPO"
    ./tools/fetch.sh tools/emulator.lock >/dev/null
    E=$REPO/.cache/emulator; R=$E/root
    rm -rf "$E"; mkdir -p "$R/documents/Books/Fiction" "$R/documents/Kids"
    unzip -q .cache/koreader-kindlepw2.zip 'koreader/*' -d "$R"
    cp -r profiles/kindle-pw3/tests/fixtures/current/. "$R/"
    echo 4826 > "$R/koreader/kids-pin.txt"
    mk=profiles/kindle-pw3/tests/e2e/make_epub.sh
    sh "$mk" "$R/documents/Books/Fiction/Adult Test Book - Tester.epub" "Adult Test Book" 10
    for b in "Kids Book One" "Kids Book Two"; do sh "$mk" "$R/documents/Kids/$b - Tester.epub" "$b" 10; done
    printf 'return { owner_message = "If found: Test Owner 000" }\n' > "$E/local.lua"
    KK_LOCAL=$E/local.lua KK_ROOT=$R KK_BACKUP_DIR=$E/backup ./deploy.sh kindle-pw3 --no-eject >"$E/deploy.txt" 2>&1 ||
        { tail -5 "$E/deploy.txt" >&2; exit 1; }
    echo "copying to the emulated Kindle and rebooting it (about 5 minutes)"
    guest 'rm -rf /mnt/us/koreader /mnt/us/koreader-kids /mnt/us/documents/Books /mnt/us/documents/Kids'
    tar -C "$R" -cf - . | guest 'tar -xf - -C /mnt/us && sync'
    guest '(sleep 1; reboot) >/dev/null 2>&1 &'
    sleep 20
    wait_home
    echo "ready: Books and Kids Books are in the Kindle's Library"
}

cmd=${1:-}; [ $# -eq 0 ] || shift
case $cmd in
    start) cd "$EE"; exec ./eink run "$M" --headless --qmp-socket --serial-socket ;;
    push) push ;;
    shot) out=$(realpath "${1:?shot needs a file}"); qmp screendump "$out" >/dev/null; echo "$out" ;;
    tap) qmp tap "${1:?tap X Y}" "${2:?tap X Y}" --size 1072 1448 >/dev/null ;;
    # The emulator turns the Kindle's sleep off at boot, so allow it first.
    power) guest 'lipc-set-prop com.lab126.powerd preventScreenSaver 0; powerd_test -p' ;;
    ssh) guest "$@" ;;
    stop) guest sync || true; qmp quit >/dev/null ;;
    *) sed -n '2,/^set -eu/{/^set/d;s/^# \{0,1\}//;p}' "$0" >&2; exit 2 ;;
esac
