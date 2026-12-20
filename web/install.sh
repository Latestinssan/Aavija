#!/bin/sh
# =====================================================================
#  આવી જા (Aavija) — macOS installer
#  Install:  curl -fsSL https://aavija.ponsrischool.in/install.sh | sh
#  Repo:     https://github.com/Latestinssan/Aavija
#  Palette:  cyan-400 #22D3EE → sky-400 #38BDF8 → blue-500 #3B82F6
# =====================================================================
set -eu

REPO="Latestinssan/Aavija"
ASSET="Aavija-macOS.dmg"
URL="https://github.com/${REPO}/releases/latest/download/${ASSET}"
SUM_URL="${URL}.sha256"
API="https://api.github.com/repos/${REPO}/releases/latest"
INSTALL_DIR="${AAVIJA_INSTALL_DIR:-/Applications}"
APP_NAME="Aavija.app"
STEPS=5
STEP=0
MOUNT=""
TMP=""
BACKUP=""
BACKUP_TAKEN=0
INSTALL_OK=0
BANNER_PID=""
BANNER_SCROLL=0
COLOR_MODE=""

# ---------------------------------------------------------------- colours
# Site gradient: from-cyan-400 via-sky-400 to-blue-500 (tailwind palette)
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  case "${COLORTERM:-}" in
    *truecolor*|*24bit*|*24BIT*)
      G1=$(printf '\033[38;2;34;211;238m')   # #22D3EE cyan-400
      G2=$(printf '\033[38;2;45;201;241m')   # #2DC9F1
      G3=$(printf '\033[38;2;56;189;248m')   # #38BDF8 sky-400
      G4=$(printf '\033[38;2;58;163;250m')   # #3AA3FA
      G5=$(printf '\033[38;2;59;130;246m')   # #3B82F6 blue-500
      ;;
    *)
      if [ "$(tput colors 2>/dev/null || echo 0)" -ge 256 ]; then
        G1=$(printf '\033[38;5;51m')
        G2=$(printf '\033[38;5;45m')
        G3=$(printf '\033[38;5;39m')
        G4=$(printf '\033[38;5;33m')
        G5=$(printf '\033[38;5;69m')
      else
        G1=$(printf '\033[36m'); G2=$G1; G3=$G1; G4=$G1; G5=$G1
      fi
      ;;
  esac
  R=$(printf '\033[31m'); G=$(printf '\033[32m'); Y=$(printf '\033[33m')
  D=$(printf '\033[2m');  N=$(printf '\033[0m'); BOLD=$(printf '\033[1m')
else
  G1=""; G2=""; G3=""; G4=""; G5=""
  R=""; G=""; Y=""; D=""; N=""; BOLD=""
fi

# ---------------------------------------------------------------- helpers
pause_banner() {
  if [ -n "$BANNER_PID" ]; then
    kill -STOP "$BANNER_PID" 2>/dev/null || true
  fi
}
resume_banner() {
  if [ -n "$BANNER_PID" ]; then
    kill -CONT "$BANNER_PID" 2>/dev/null || true
  fi
}
stop_banner() {
  if [ -n "$BANNER_PID" ]; then
    kill -CONT "$BANNER_PID" 2>/dev/null || true
    kill "$BANNER_PID" 2>/dev/null || true
    wait "$BANNER_PID" 2>/dev/null || true
    BANNER_PID=""
  fi
  if [ "$BANNER_SCROLL" = "1" ]; then
    printf '\0337\033[r\0338\033[?25h' 2>/dev/null || true
    BANNER_SCROLL=0
  fi
}
run_sudo() {
  pause_banner
  sudo "$@"
  _rc=$?
  resume_banner
  return $_rc
}
banner() {
  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != "dumb" ]; then
    case "${COLORTERM:-}" in
      *truecolor*|*24bit*|*24BIT*) COLOR_MODE="truecolor" ;;
      *)
        if [ "$(tput colors 2>/dev/null || echo 0)" -ge 256 ]; then
          COLOR_MODE="256"
        else
          COLOR_MODE="16"
        fi
        ;;
    esac

    TERM_LINES=$(tput lines 2>/dev/null || echo 24)
    if [ "$TERM_LINES" -ge 14 ]; then
      printf '\033[2J\033[H\033[?25l\n'
      PIN_HEADER=1
    else
      printf '\033[?25l\n'
      PIN_HEADER=0
    fi

    awk -v mode="$COLOR_MODE" -v pin="$PIN_HEADER" '
    BEGIN {
      rows[1] = "  ####      ####    ##    ##  ######    ######    ####  "
      rows[2] = "##    ##  ##    ##  ##    ##    ##          ##  ##    ##"
      rows[3] = "########  ########  ##    ##    ##          ##  ########"
      rows[4] = "##    ##  ##    ##   ##  ##     ##    ##    ##  ##    ##"
      rows[5] = "##    ##  ##    ##    ####    ######   ######   ##    ##"
      W = 56
      H = 5

      for (y = 1; y <= H; y++) {
        for (x = 1; x <= W; x++) {
          g[y, x] = (substr(rows[y], x, 1) == "#") ? 1 : 0
        }
      }
      for (y = 1; y <= H; y++) {
        for (x = 1; x <= W; x++) {
          h[y, x] = 0
          if (!g[y, x]) {
            if ((x > 1 && g[y, x - 1]) || (x < W && g[y, x + 1]) || (y > 1 && g[y - 1, x]) || (y < H && g[y + 1, x])) {
              h[y, x] = 1
            }
          }
        }
      }

      # 256-color cyan -> electric blue -> violet ramp
      c256[0] = 51; c256[1] = 39; c256[2] = 33; c256[3] = 63; c256[4] = 99; c256[5] = 135
      PI2 = 6.283185307
      reveal_frames = 12
      frames = (pin == 1) ? reveal_frames : 34

      for (f = 1; f <= frames; f++) {
        if (f > 1) printf "\033[8A"
        reveal = (f <= reveal_frames) ? (f / reveal_frames) : 1.0
        sweep_shift = (f - 1) * 0.014

        for (y = 1; y <= H; y++) {
          line = ""
          last_esc = ""
          for (x = 1; x <= W; x++) {
            t = ((x - 1) / (W - 1)) * 0.85 + ((y - 1) / (H - 1)) * 0.15
            local = (reveal - t * 0.45) / 0.55

            ch = " "
            bri = 0
            if (g[y, x]) {
              if (local > 0.78)      { ch = "█"; bri = 1.00 }
              else if (local > 0.52) { ch = "▓"; bri = 0.82 }
              else if (local > 0.28) { ch = "▒"; bri = 0.58 }
              else if (local > 0.05) { ch = "░"; bri = 0.35 }
            } else if (h[y, x]) {
              if (local > 0.08 && local <= 0.55) { ch = "░"; bri = 0.24 }
            }

            if (ch == " ") {
              if (last_esc != "") { line = line "\033[0m"; last_esc = "" }
              line = line " "
            } else {
              t_flow = (pin == 0 && f == frames) ? t : (0.5 - 0.5 * cos(PI2 * (t * 0.85 - sweep_shift)))
              esc = color_esc(mode, t_flow, bri)
              if (esc != last_esc) { line = line esc; last_esc = esc }
              line = line ch
            }
          }
          if (last_esc != "") line = line "\033[0m"
          printf "%s\033[K\n", line
        }

        # Smoothly expanding divider
        div_w = int(52 * (reveal > 0.85 ? 1 : reveal / 0.85))
        div = ""
        for (i = 1; i <= div_w; i++) div = div "─"
        div_t = (pin == 0 && f == frames) ? 0.25 : (0.5 - 0.5 * cos(PI2 * (0.25 - sweep_shift)))
        printf "  %s%s\033[0m\033[K\n", color_esc(mode, div_t, 0.65), div

        # Taglines fade in near the end of reveal
        if (reveal >= 0.65) {
          tag_esc = (reveal >= 0.92) ? "\033[2m" : "\033[2;38;5;240m"
          printf "%s        a i r d r o p   f o r   e v e r y o n e\033[0m\033[K\n", tag_esc
          printf "%s       grab it in mid-air · release it anywhere\033[0m\033[K\n", tag_esc
        } else {
          printf "\033[K\n\033[K\n"
        }

        fflush()
        if (f < frames) system("sleep 0.055")
      }
      printf "\n"
      fflush()
    }

    function color_esc(mode, t, bri,    u, r, g_c, b, idx) {
      if (mode == "truecolor") {
        # Cyan (#22D3EE) -> Electric Blue (#3B82F6) -> Violet (#8B5CF6)
        if (t <= 0.5) {
          u = t * 2
          r = 34 + (59 - 34) * u
          g_c = 211 + (130 - 211) * u
          b = 238 + (246 - 238) * u
        } else {
          u = (t - 0.5) * 2
          r = 59 + (139 - 59) * u
          g_c = 130 + (92 - 130) * u
          b = 246 + (246 - 246) * u
        }
        r = int(r * bri); g_c = int(g_c * bri); b = int(b * bri)
        return sprintf("\033[38;2;%d;%d;%dm", r, g_c, b)
      } else if (mode == "256") {
        idx = int(t * 5.99)
        if (bri < 0.45) return "\033[2;38;5;" c256[idx] "m"
        return "\033[38;5;" c256[idx] "m"
      } else {
        if (bri < 0.45) return "\033[2;36m"
        return "\033[36m"
      }
    }
    '
    printf '\033[?25h'

    if [ "$PIN_HEADER" = "1" ]; then
      printf '\033[11;%dr\033[11;1H' "$TERM_LINES"
      BANNER_SCROLL=1
      awk -v mode="$COLOR_MODE" '
      BEGIN {
        rows[1] = "  ####      ####    ##    ##  ######    ######    ####  "
        rows[2] = "##    ##  ##    ##  ##    ##    ##          ##  ##    ##"
        rows[3] = "########  ########  ##    ##    ##          ##  ########"
        rows[4] = "##    ##  ##    ##   ##  ##     ##    ##    ##  ##    ##"
        rows[5] = "##    ##  ##    ##    ####    ######   ######   ##    ##"
        W = 56; H = 5
        for (y = 1; y <= H; y++)
          for (x = 1; x <= W; x++)
            g[y, x] = (substr(rows[y], x, 1) == "#") ? 1 : 0
        c256[0] = 51; c256[1] = 39; c256[2] = 33; c256[3] = 63; c256[4] = 99; c256[5] = 135
        PI2 = 6.283185307
        div = ""
        for (i = 1; i <= 52; i++) div = div "─"
        sweep_shift = 12 * 0.014

        while (1) {
          sweep_shift += 0.014
          buf = "\0337\033[2;1H"
          for (y = 1; y <= H; y++) {
            line = ""
            last_esc = ""
            for (x = 1; x <= W; x++) {
              if (!g[y, x]) {
                if (last_esc != "") { line = line "\033[0m"; last_esc = "" }
                line = line " "
              } else {
                t = ((x - 1) / (W - 1)) * 0.85 + ((y - 1) / (H - 1)) * 0.15
                t_flow = 0.5 - 0.5 * cos(PI2 * (t * 0.85 - sweep_shift))
                esc = color_esc(mode, t_flow)
                if (esc != last_esc) { line = line esc; last_esc = esc }
                line = line "█"
              }
            }
            if (last_esc != "") line = line "\033[0m"
            buf = buf line "\033[K\n"
          }
          div_t = 0.5 - 0.5 * cos(PI2 * (0.25 - sweep_shift))
          buf = buf "  " color_esc(mode, div_t) div "\033[0m\033[K\0338"
          printf "%s", buf
          fflush()
          system("sleep 0.07")
        }
      }
      function color_esc(mode, t,    u, r, g_c, b, idx) {
        if (mode == "truecolor") {
          if (t <= 0.5) {
            u = t * 2
            r = 34 + (59 - 34) * u
            g_c = 211 + (130 - 211) * u
            b = 238 + (246 - 238) * u
          } else {
            u = (t - 0.5) * 2
            r = 59 + (139 - 59) * u
            g_c = 130 + (92 - 130) * u
            b = 246 + (246 - 246) * u
          }
          return sprintf("\033[38;2;%d;%d;%dm", int(r), int(g_c), int(b))
        } else if (mode == "256") {
          idx = int(t * 5.99)
          return "\033[38;5;" c256[idx] "m"
        } else {
          return "\033[36m"
        }
      }
      ' &
      BANNER_PID=$!
    fi
  else
    printf '\n'
    printf '%s\n' "  ████      ████    ██    ██  ██████    ██████    ████  "
    printf '%s\n' "██    ██  ██    ██  ██    ██    ██          ██  ██    ██"
    printf '%s\n' "████████  ████████  ██    ██    ██          ██  ████████"
    printf '%s\n' "██    ██  ██    ██   ██  ██     ██    ██    ██  ██    ██"
    printf '%s\n' "██    ██  ██    ██    ████    ██████   ██████   ██    ██"
    printf '%s\n' "  ──────────────────────────────────────────────────────"
    printf '%s\n' "        a i r d r o p   f o r   e v e r y o n e"
    printf '%s\n' "       grab it in mid-air · release it anywhere"
    printf '\n'
  fi
}

step() {
  STEP=$((STEP + 1))
  printf '%s\n' "  ${BOLD}${G3}[${STEP}/${STEPS}]${N} ${BOLD}${1}${N}"
}
ok()   { printf '%s\n' "  ${G}✓${N} ${1}"; }
info() { printf '%s\n' "  ${D}·${N} ${1}"; }
warn() { printf '%s\n' "  ${Y}!${N} ${1}"; }
die()  { printf '%s\n' "  ${R}✗${N} ${1}" >&2; cleanup; exit 1; }

cleanup() {
  stop_banner
  # Roll back: if the new install never landed, put the old app back
  if [ "$INSTALL_OK" != "1" ] && [ "$BACKUP_TAKEN" = "1" ] \
     && [ -n "$BACKUP" ] && [ -d "$BACKUP" ] && [ ! -d "${INSTALL_DIR}/${APP_NAME}" ]; then
    printf '%s\n' "  ${Y}!${N} Install did not finish — restoring the previous ${APP_NAME}." >&2
    if [ -w "$INSTALL_DIR" ]; then
      mv "$BACKUP" "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true
    else
      sudo -p "  Password for ${INSTALL_DIR}: " mv "$BACKUP" "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true
    fi
  fi
  if [ -t 1 ]; then
    printf '\033[?25h' 2>/dev/null || true
  fi
  if [ -n "$MOUNT" ]; then
    hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
  fi
  if [ -n "$TMP" ]; then
    rm -rf "$TMP" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

clear_line() { printf '\033[2K\r' 2>/dev/null || true; }

# ---------------------------------------------------------------- checks
[ "$(uname -s)" = "Darwin" ] || die "Aavija's installer only supports macOS."
command -v curl >/dev/null 2>&1 || die "curl is required (it ships with macOS)."

ARCH=$(uname -m)
case "$ARCH" in
  arm64) ARCH_LABEL="Apple Silicon" ;;
  *)     ARCH_LABEL="Intel" ;;
esac
OS_VERSION=$(sw_vers -productVersion 2>/dev/null || echo "unknown")

banner
printf '%s\n' "  ${D}macOS ${OS_VERSION} · ${ARCH_LABEL} · installs to ${INSTALL_DIR}${N}"
printf '\n'

# ------------------------------------------------------------- [1/5]
step "Checking for the latest release…"
LATEST=$(curl -fsSL --retry 2 --max-time 15 "$API" 2>/dev/null \
  | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1 || true)
LATEST=${LATEST:-"latest"}
ok "Aavija ${LATEST}"

case "$OS_VERSION" in
  1[0-3].*|9.*) warn "Aavija targets macOS 14+ — it may not run on ${OS_VERSION}." ;;
esac
if [ -d "${INSTALL_DIR}/${APP_NAME}" ]; then
  warn "Existing install found — it will be kept as ${APP_NAME}.backup"
fi

# ------------------------------------------------------------- [2/5]
step "Downloading ${ASSET}…"
TMP=$(mktemp -d /tmp/aavija-install.XXXXXX)
DMG="${TMP}/${ASSET}"
if [ -t 2 ]; then
  CURL_DL="curl -fL --retry 3 --connect-timeout 15 --progress-bar --max-time 900 --speed-limit 5120 --speed-time 30"
else
  CURL_DL="curl -fsSL --retry 3 --connect-timeout 15 --max-time 900 --speed-limit 5120 --speed-time 30"
  info "downloading…"
fi

# Up to 4 attempts, resuming a partial file when the connection drops
DL_OK=0
for attempt in 1 2 3 4; do
  if [ "$attempt" -gt 1 ]; then
    warn "Connection dropped — resuming (attempt ${attempt}/4)…"
    sleep 2
  fi
  if [ -f "$DMG" ] && [ "$(stat -f%z "$DMG" 2>/dev/null || echo 0)" -gt 0 ]; then
    RESUME="-C -"
  else
    RESUME=""
  fi
  if $CURL_DL $RESUME -o "$DMG" "$URL"; then
    DL_OK=1
    break
  fi
done
clear_line
[ "$DL_OK" = "1" ] || die "Download failed after 4 attempts — check your connection and try again."

FILE_SIZE=$(stat -f%z "$DMG" 2>/dev/null || echo 0)
[ "$FILE_SIZE" -ge 1048576 ] || die "Downloaded file looks corrupt (${FILE_SIZE} bytes)."
ok "$(du -h "$DMG" | cut -f1 | tr -d ' ') downloaded"

# ------------------------------------------------------------- [3/5]
step "Verifying SHA-256…"
COMPUTED=$(shasum -a 256 "$DMG" | awk '{print $1}')
if curl -fsSL --retry 2 --max-time 15 -o "${TMP}/published.sha256" "$SUM_URL" 2>/dev/null; then
  EXPECTED=$(awk 'NF {print $1; exit}' "${TMP}/published.sha256")
  if [ -n "$EXPECTED" ] && [ "$(printf '%s' "$EXPECTED" | tr 'A-F' 'a-f')" = "$COMPUTED" ]; then
    SHA_NOTE="verified against the published checksum"
    ok "SHA-256 matches the published checksum"
  else
    die "SHA-256 mismatch — expected ${EXPECTED:-<none>}, got ${COMPUTED}."
  fi
else
  SHA_NOTE="computed · no published checksum for ${LATEST} yet"
  warn "No published checksum for ${LATEST} — could not verify authenticity."
  ok "SHA-256 computed (integrity only, not authenticity)"
fi
info "${D}${COMPUTED}${N}"

# ------------------------------------------------------------- [4/5]
step "Verifying disk image & installing → ${INSTALL_DIR}…"
if hdiutil verify "$DMG" -quiet; then
  ok "Apple disk image integrity verified"
else
  warn "Could not verify disk image checksum — continuing."
fi

MOUNT="${TMP}/mnt"
mkdir -p "$MOUNT"
hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" -quiet \
  || die "Could not mount the disk image."
[ -d "${MOUNT}/${APP_NAME}" ] || die "Disk image does not contain ${APP_NAME}."

# Make sure the target folder exists (custom AAVIJA_INSTALL_DIR may not)
if [ ! -d "$INSTALL_DIR" ]; then
  if mkdir -p "$INSTALL_DIR" 2>/dev/null; then
    :
  else
    run_sudo -p "  Password to create ${INSTALL_DIR}: " mkdir -p "$INSTALL_DIR" \
      || die "Could not create ${INSTALL_DIR}."
  fi
fi

# Keep the previous install until the new one is in place (rollback on failure)
BACKUP="${INSTALL_DIR}/${APP_NAME}.backup"
BACKUP_TAKEN=0
if [ -d "${INSTALL_DIR}/${APP_NAME}" ]; then
  warn "Existing install found — keeping it as ${APP_NAME}.backup"
  if [ -w "$INSTALL_DIR" ]; then
    rm -rf "$BACKUP"
    mv "${INSTALL_DIR}/${APP_NAME}" "$BACKUP"
  else
    run_sudo -p "  Password for ${INSTALL_DIR}: " rm -rf "$BACKUP"
    run_sudo -p "  Password for ${INSTALL_DIR}: " mv "${INSTALL_DIR}/${APP_NAME}" "$BACKUP" \
      || die "Could not move the existing install aside."
  fi
  BACKUP_TAKEN=1
fi

if [ -w "$INSTALL_DIR" ]; then
  ditto "${MOUNT}/${APP_NAME}" "${INSTALL_DIR}/${APP_NAME}"
else
  if ! ( : < /dev/tty ) 2>/dev/null; then
    die "Administrator password required to write to ${INSTALL_DIR} — re-run in an interactive terminal."
  fi
  info "Administrator rights are required for ${INSTALL_DIR}."
  run_sudo -p "  Password for ${INSTALL_DIR}: " ditto "${MOUNT}/${APP_NAME}" "${INSTALL_DIR}/${APP_NAME}" \
    || die "Installation failed."
fi

[ -d "${INSTALL_DIR}/${APP_NAME}" ] || die "Installation did not produce ${APP_NAME}."

hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
MOUNT=""

# Drop the Gatekeeper quarantine flag (curl downloads are unsigned builds)
if [ -w "${INSTALL_DIR}/${APP_NAME}" ]; then
  xattr -dr com.apple.quarantine "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true
else
  run_sudo -p "  Password for ${INSTALL_DIR}: " \
    xattr -dr com.apple.quarantine "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true
fi

APP_VER=$(defaults read "${INSTALL_DIR}/${APP_NAME}/Contents/Info.plist" \
  CFBundleShortVersionString 2>/dev/null || true)
INSTALL_OK=1
ok "${APP_NAME} installed${APP_VER:+ · version ${APP_VER}}"

# ------------------------------------------------------------- [5/5]
step "Cleaning up…"
rm -rf "$TMP" 2>/dev/null || true
TMP=""
ok "Temporary files removed"
if [ "$BACKUP_TAKEN" = "1" ]; then
  info "Previous install kept at ${BACKUP}"
  info "remove it with:  rm -rf \"${BACKUP}\""
fi

printf '\n'
printf '%s\n' "  ${G}${BOLD}✓ Aavija ${APP_VER:-$LATEST} installed${N}"
printf '%s\n' "  ${D}  release ${LATEST} · macOS ${OS_VERSION} · ${ARCH_LABEL}${N}"
printf '%s\n' "  ${D}  SHA-256 ${SHA_NOTE}${N}"
printf '%s\n' "  ${D}  → Launch it from Applications, or run:  open -a Aavija${N}"
printf '%s\n' "  ${D}  → Pair two devices on the same Wi-Fi with a 6-digit PIN,${N}"
printf '%s\n' "  ${D}    then GRAB with a fist and RELEASE with an open palm.${N}"
printf '\n'
printf '%s\n' "  ${G1}Built with ${R}♥${G1} by ${BOLD}Preet Patel${N}${D} (@preert)${N}"
printf '%s\n' "  ${D}github.com/Latestinssan/Aavija · aavija.ponsrischool.in${N}"
printf '\n'

stop_banner
if command -v open >/dev/null 2>&1; then
  printf '%s\n' "  ${G3}▸${N} Launching Aavija…"
  printf '\n'
  open "${INSTALL_DIR}/${APP_NAME}" >/dev/null 2>&1 || true
fi
