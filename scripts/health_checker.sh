#!/usr/bin/env bash
# Report whether an application is UP or DOWN based on its HTTP status code.
# Exit codes: 0 = UP, 1 = DOWN, 2 = usage error
set -uo pipefail

usage() {
  echo "Usage: $0 [-t timeout] [-r retries] [-l logfile] [-k] [-c cacert] URL" >&2
  exit 2
}

timeout=5 retries=3 logfile=health.log
curl_opts=()
while getopts "t:r:l:c:kh" opt; do
  case $opt in
    t) timeout=$OPTARG ;;
    r) retries=$OPTARG ;;
    l) logfile=$OPTARG ;;
    c) curl_opts+=(--cacert "$OPTARG") ;;
    k) curl_opts+=(--insecure) ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 1 && $timeout =~ ^[1-9][0-9]*$ && $retries =~ ^[1-9][0-9]*$ ]] || usage
url=$1

log() { echo "$(date '+%Y-%m-%dT%H:%M:%S%z') $*" | tee -a "$logfile"; }

for ((i = 1; i <= retries; i++)); do
  # curl prints 000 when there is no HTTP response (DNS, refused, timeout, TLS)
  result=$(curl -sS -o /dev/null -L --max-time "$timeout" "${curl_opts[@]}" \
           -w '%{http_code} %{time_total}' "$url" 2>/dev/null)
  rc=$?
  read -r code seconds <<< "$result"
  if [[ $rc -eq 0 && $code =~ ^[23] ]]; then
    log "UP url=$url status=$code time=${seconds}s attempt=$i"
    exit 0
  fi
  ((i < retries)) && sleep 2
done

log "DOWN url=$url status=${code:-000} curl_exit=$rc attempts=$retries"
exit 1
