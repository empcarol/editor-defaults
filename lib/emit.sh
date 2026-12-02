# shellcheck shell=bash
# Read config/editor-defaults.toml and render editor rule blocks.

set -o pipefail

CONFIG_RELATIVE="config/editor-defaults.toml"

die() {
  printf 'editor-defaults: %s\n' "$1" >&2
  exit 1
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

strip_comment() {
  printf '%s' "${1%%#*}"
}

clean_line() {
  trim "$(strip_comment "$1")"
}

config_path() {
  local root="${1:-.}"
  local candidate="${root}/${CONFIG_RELATIVE}"
  [ -f "$candidate" ] || die "missing config file: $candidate"
  printf '%s' "$candidate"
}

section_name() {
  local name="$1"
  if [ "${#name}" -lt 2 ]; then
    printf '%s' "$name"
    return 0
  fi
  printf '%s' "${name:1:${#name}-2}"
}

unquote() {
  printf '%s' "$1" | tr -d '"'
}

is_number() {
  case "$1" in
    ''|*[!0-9]*) return 1 ;;
    *) return 0 ;;
  esac
}

list_sections() {
  local file line
  file="$(config_path "${1:-.}")"
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(clean_line "$line")"
    [ -n "$line" ] || continue
    if [ "${line:0:1}" = "[" ] && [ "${line: -1}" = "]" ]; then
      section_name "$line"
      printf '\n'
    fi
  done < "$file"
}

section_keys() {
  local root="$1" wanted="$2"
  local file line current="" name
  file="$(config_path "$root")"
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(clean_line "$line")"
    [ -n "$line" ] || continue
    if [ "${line:0:1}" = "[" ] && [ "${line: -1}" = "]" ]; then
      current="$(section_name "$line")"
      continue
    fi
    [ "$current" = "$wanted" ] || continue
    case "$line" in
      *=*)
        name="$(trim "${line%%=*}")"
        printf '%s\n' "$name"
        ;;
    esac
  done < "$file"
}

section_value() {
  local root="$1" wanted="$2" key="$3"
  local file line current="" name value
  file="$(config_path "$root")"
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(clean_line "$line")"
    [ -n "$line" ] || continue
    if [ "${line:0:1}" = "[" ] && [ "${line: -1}" = "]" ]; then
      current="$(section_name "$line")"
      continue
    fi
    [ "$current" = "$wanted" ] || continue
    case "$line" in
      *=*)
        name="$(trim "${line%%=*}")"
        value="$(trim "${line#*=}")"
        if [ "$name" = "$key" ]; then
          unquote "$value"
          printf '\n'
          return 0
        fi
        ;;
    esac
  done < "$file"
  return 1
}

glob_for() {
  case "$1" in
    global) printf '*' ;;
    shell) printf '*.{sh,bash}' ;;
    python) printf '*.{py,pyi}' ;;
    go) printf '*.go' ;;
    rust) printf '*.rs' ;;
    makefile) printf '{Makefile,*.mk}' ;;
    json) printf '*.{json,jsonc}' ;;
    *) printf '*' ;;
  esac
}

emit_ini() {
  local root="$1" section key value
  for section in $(list_sections "$root"); do
    printf '[%s]\n' "$(glob_for "$section")"
    while IFS= read -r key; do
      [ -n "$key" ] || continue
      value="$(section_value "$root" "$section" "$key")" || continue
      printf '%s = %s\n' "$key" "$value"
    done < <(section_keys "$root" "$section")
    printf '\n'
  done
}

emit_json() {
  local root="$1" section key value first_section=1 first_key
  printf '{\n'
  for section in $(list_sections "$root"); do
    if [ "$first_section" -eq 0 ]; then
      printf ',\n'
    fi
    first_section=0
    printf '  "%s": {\n' "$section"
    first_key=1
    while IFS= read -r key; do
      [ -n "$key" ] || continue
      value="$(section_value "$root" "$section" "$key")" || continue
      if [ "$first_key" -eq 0 ]; then
        printf ',\n'
      fi
      first_key=0
      if [ "$value" = "true" ] || [ "$value" = "false" ] || is_number "$value"; then
        printf '    "%s": %s' "$key" "$value"
      else
        printf '    "%s": "%s"' "$key" "$value"
      fi
    done < <(section_keys "$root" "$section")
    printf '\n  }'
  done
  printf '\n}\n'
}
