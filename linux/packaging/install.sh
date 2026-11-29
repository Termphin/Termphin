#!/bin/sh
set -eu

BASE="${TERMPHIN_DOWNLOAD_BASE:-https://github.com/Termphin/Termphin/releases/latest/download}"
ARCHIVE="Termphin-linux-x86_64.tar.gz"
SCRIPT_URL="https://termphin.dev/install.sh"
AGENT_URL="https://termphin.dev/agent/install.sh"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
ROOT="$HOME/.local/opt/termphin"
DESKTOP="$DATA/applications/dev.termphin.termphin.desktop"
ICON="$DATA/icons/hicolor/512x512/apps/dev.termphin.termphin.png"
MIN_GLIBC="2.35"
TMP=""
DRY_RUN=0

case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
  *UTF-8*|*utf-8*|*UTF8*|*utf8*) OK="✓"; BAD="✗"; FRAMES="⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏" ;;
  *) OK="+"; BAD="x"; FRAMES="- \\ | /" ;;
esac

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != "dumb" ]; then
  FANCY=1
  ESC=$(printf '\033')
  case "${COLORTERM:-}" in
    truecolor|24bit)
      BLUE="${ESC}[38;2;77;163;255m"; GREEN="${ESC}[38;2;97;217;154m"
      RED="${ESC}[38;2;255;115;115m"; GRAY="${ESC}[38;2;133;147;160m" ;;
    *)
      BLUE="${ESC}[38;5;75m"; GREEN="${ESC}[38;5;78m"; RED="${ESC}[38;5;203m"; GRAY="${ESC}[38;5;245m" ;;
  esac
  BOLD="${ESC}[1m"; RESET="${ESC}[0m"; CLEAR="${ESC}[2K"
else
  FANCY=0
  BLUE=""; GREEN=""; RED=""; GRAY=""; BOLD=""; RESET=""; CLEAR=""
fi

say() { printf '%s\n' "$*"; }

muted() { printf '  %s%s%s\n' "$GRAY" "$*" "$RESET"; }

tilde() {
  case "$1" in
    "$HOME"/*) printf '~%s' "${1#"$HOME"}" ;;
    *) printf '%s' "$1" ;;
  esac
}

heading() {
  printf '\n  %s%s%s%s\n' "$BOLD" "$1" "$2" "$RESET"
  [ -n "${3:-}" ] && printf '  %s%s%s\n' "$GRAY" "$3" "$RESET"
  printf '\n'
}

field() {
  printf '  %s%-9s%s %s\n' "$GRAY" "$1" "$RESET" "$2"
}

fail() {
  printf '  %s%s%s %s\n' "$RED" "$BAD" "$RESET" "$*" >&2
  exit 1
}

step() {
  label="$1"; shift
  log="$TMP/step.log"
  if [ "$FANCY" = 0 ]; then
    say "$label..."
    "$@" >"$log" 2>&1 || { cat "$log" >&2; fail "$label failed."; }
    return
  fi
  "$@" >"$log" 2>&1 &
  job=$!
  while kill -0 "$job" 2>/dev/null; do
    for frame in $FRAMES; do
      kill -0 "$job" 2>/dev/null || break
      printf '\r%s  %s%s%s %s' "$CLEAR" "$BLUE" "$frame" "$RESET" "$label"
      sleep 0.08
    done
  done
  if wait "$job"; then
    printf '\r%s  %s%s%s %s\n' "$CLEAR" "$GREEN" "$OK" "$RESET" "$label"
  else
    printf '\r%s  %s%s%s %s\n' "$CLEAR" "$RED" "$BAD" "$RESET" "$label"
    sed 's/^/    /' "$log" >&2
    exit 1
  fi
}

refresh_menu() {
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q "$DATA/applications" 2>/dev/null || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t "$DATA/icons/hicolor" 2>/dev/null || true
  fi
}

uninstall() {
  rm -rf "$ROOT"
  rm -f "$DESKTOP" "$ICON"
  refresh_menu
  heading "$GREEN" "Termphin is removed"
  muted "Your machines and settings stay in $(tilde "$DATA/dev.termphin.termphin");"
  muted "delete that folder to remove them too."
  printf '\n'
}

newer_or_same() {
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$2" ]
}

install_hint() {
  if command -v apt-get >/dev/null 2>&1; then muted "sudo apt-get install libgtk-3-0 libsecret-1-0 libegl1 libgles2"
  elif command -v dnf >/dev/null 2>&1; then muted "sudo dnf install gtk3 libsecret libglvnd-egl libglvnd-gles"
  elif command -v pacman >/dev/null 2>&1; then muted "sudo pacman -S gtk3 libsecret libglvnd"
  elif command -v zypper >/dev/null 2>&1; then muted "sudo zypper install libgtk-3-0 libsecret-1-0 libEGL1 libGLESv2-2"
  fi
}

check_system() {
  [ "$(uname -s)" = "Linux" ] || fail "This installer is for Linux."
  [ "$(uname -m)" = "x86_64" ] || fail "Only x86_64 builds exist for now; this machine is $(uname -m)."
  case "$(ldd --version 2>&1 | head -n1 || true)" in
    *musl*) fail "This system uses musl; Termphin needs glibc $MIN_GLIBC or newer." ;;
  esac
  glibc=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}' || true)
  if [ -n "$glibc" ] && ! newer_or_same "$glibc" "$MIN_GLIBC"; then
    fail "This system has glibc $glibc; Termphin needs $MIN_GLIBC or newer (Ubuntu 22.04, Debian 12 and later)."
  fi
  command -v sha256sum >/dev/null 2>&1 || fail "sha256sum is missing; install coreutils."
  command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 || fail "Neither curl nor wget is installed."
  if command -v ldconfig >/dev/null 2>&1; then
    libs=$(ldconfig -p 2>/dev/null || true)
    if [ -n "$libs" ]; then
      missing=""
      printf '%s' "$libs" | grep -q 'libgtk-3\.so\.0' || missing="$missing GTK 3"
      printf '%s' "$libs" | grep -q 'libsecret-1\.so\.0' || missing="$missing libsecret"
      printf '%s' "$libs" | grep -q 'libEGL\.so\.1' || missing="$missing EGL"
      printf '%s' "$libs" | grep -q 'libGLESv2\.so\.2' || missing="$missing GLES"
      if [ -n "$missing" ]; then
        printf '  %s%s%s Termphin needs%s, which this system does not have. Install it with:\n' "$RED" "$BAD" "$RESET" "$missing" >&2
        install_hint
        exit 1
      fi
    fi
  fi
}

fetch() {
  if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"
  else wget -q "$1" -O "$2"
  fi
}

download() {
  fetch "$BASE/$ARCHIVE" "$TMP/$ARCHIVE"
  fetch "$BASE/$ARCHIVE.sha256" "$TMP/$ARCHIVE.sha256"
}

verify() {
  (cd "$TMP" && sha256sum -c --status "$ARCHIVE.sha256") || {
    echo "The download is damaged (checksum mismatch); try again."
    return 1
  }
}

unpack() {
  mkdir -p "$TMP/unpacked"
  tar -xzf "$TMP/$ARCHIVE" -C "$TMP/unpacked" --strip-components=1
  [ -x "$TMP/unpacked/termphin" ] || { echo "The archive holds no termphin binary."; return 1; }
}

put_in_place() {
  name="$1"
  mkdir -p "$ROOT/versions"
  previous=""
  if [ -L "$ROOT/current" ]; then previous=$(basename "$(readlink "$ROOT/current")"); fi
  if [ "$name" != "$previous" ]; then
    rm -rf "$ROOT/versions/$name"
    mv "$TMP/unpacked" "$ROOT/versions/$name"
  fi
  ln -sfn "versions/$name" "$ROOT/.current.$$"
  mv -f "$ROOT/.current.$$" "$ROOT/current"
  for dir in "$ROOT/versions"/*; do
    [ -d "$dir" ] || continue
    entry=$(basename "$dir")
    [ "$entry" = "$name" ] || [ "$entry" = "$previous" ] || rm -rf "$dir"
  done
  printf '{"layout": 1}\n' > "$ROOT/install.json"
}

add_to_menu() {
  mkdir -p "$(dirname "$DESKTOP")" "$(dirname "$ICON")"
  cp "$ROOT/current/share/termphin.png" "$ICON"
  cat > "$DESKTOP" <<ENTRY
[Desktop Entry]
Type=Application
Name=Termphin
Comment=SSH client
Exec="$ROOT/current/termphin" %U
TryExec=$ROOT/current/termphin
Icon=dev.termphin.termphin
Terminal=false
Categories=Network;RemoteAccess;
StartupWMClass=dev.termphin.termphin
MimeType=x-scheme-handler/ssh;x-scheme-handler/termphin;
ENTRY
  refresh_menu
}

install_termphin() {
  heading "$BLUE" "Termphin" "SSH sessions that survive lost connections"
  if [ -n "${SSH_CONNECTION:-}" ] && [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    muted "This installs the desktop app. On a server you reach over SSH you"
    muted "may want the agent instead: curl -fsSL $AGENT_URL | sh"
    printf '\n'
  fi
  check_system
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  trap 'exit 130' INT TERM
  step "Downloading Termphin" download
  step "Checking the download" verify
  step "Unpacking" unpack
  info="$TMP/unpacked/data/flutter_assets/version.json"
  version=$(sed -n 's/.*"version" *: *"\([^"]*\)".*/\1/p' "$info")
  build=$(sed -n 's/.*"build_number" *: *"\([^"]*\)".*/\1/p' "$info")
  case "$version+$build" in
    [0-9]*) ;;
    *) fail "Could not read the version from the archive." ;;
  esac
  if [ "$DRY_RUN" = 1 ]; then
    heading "$BLUE" "Dry run - nothing was changed"
    field "Version" "$version ($build)"
    field "Folder" "$(tilde "$ROOT/versions/$version+$build")"
    field "Menu" "$(tilde "$DESKTOP")"
    field "Icon" "$(tilde "$ICON")"
    if [ -L "$ROOT/current" ]; then field "Now" "$(basename "$(readlink "$ROOT/current")")"; fi
    printf '\n'
    return
  fi
  step "Installing Termphin $version" put_in_place "$version+$build"
  step "Adding it to the app menu" add_to_menu
  heading "$GREEN" "Termphin $version is installed"
  printf '  Open it from your app menu, or run %s%s%s\n' "$BLUE" "$(tilde "$ROOT/current/termphin")" "$RESET"
  muted "It keeps itself up to date. To remove it:"
  if command -v curl >/dev/null 2>&1; then
    muted "curl -fsSL $SCRIPT_URL | sh -s -- --uninstall"
  else
    muted "wget -qO- $SCRIPT_URL | sh -s -- --uninstall"
  fi
  printf '\n'
}

DRY_RUN=0
case "${1:-}" in
  --uninstall) uninstall ;;
  --dry-run) DRY_RUN=1; install_termphin ;;
  "") install_termphin ;;
  *) fail "Unknown option $1 (use --dry-run to check without installing, --uninstall to remove Termphin)." ;;
esac
