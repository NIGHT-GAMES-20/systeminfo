#!/bin/sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

BUILD_RUST=0
BUILD_VUE=0

# Switches for the background process are consumed here; everything meant for start_webgtk.sh
# is re-appended to "$@" (so values containing spaces survive), and ends up as the only args left.
argc=$#
while [ "$argc" -gt 0 ]; do
  arg="$1"
  shift
  argc=$((argc - 1))
  case "$arg" in
    # Boolean switches for background process (no value)
    --build-rust)
      BUILD_RUST=1
      ;;
    --build-vue)
      BUILD_VUE=1
      ;;

    # Flags with values for webgtk (flag + value)
    -u|--url|--kiosk-url|-m|--monitor|--target-monitor)
      if [ "$argc" -lt 1 ]; then
        echo "Error: $arg requires a value" >&2
        exit 1
      fi
      val="$1"
      shift
      argc=$((argc - 1))
      set -- "$@" "$arg" "$val"
      ;;

    # Equals-style flags for webgtk (--flag=value)
    --url=*|--kiosk-url=*|--monitor=*|--target-monitor=*)
      set -- "$@" "$arg"
      ;;

    -h|--help)
      echo "Usage: $0 [--build-rust] [--build-vue] [--kiosk-url <url>] [--monitor <index_or_name>]"
      exit 0
      ;;

    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

bg_flags=""
[ "$BUILD_RUST" -eq 1 ] && bg_flags="$bg_flags --build-rust"
[ "$BUILD_VUE" -eq 1 ] && bg_flags="$bg_flags --build-vue"

# bg_flags only ever holds the two fixed flags above, so word splitting here is intended.
# shellcheck disable=SC2086
sh "$SCRIPT_DIR/start_background_process.sh" $bg_flags
sh "$SCRIPT_DIR/start_webgtk.sh" "$@"
