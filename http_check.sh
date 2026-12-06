#!/bin/bash

url="https://google.com"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$SCRIPT_DIR/incidents.log"
STATE_FILE="$SCRIPT_DIR/incident_state.txt"
RECOVERY_FILE="$SCRIPT_DIR/recovery_state.txt"
source "$SCRIPT_DIR/database.sh"

log_incident() {
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "$timestamp | $1 | $2 | $3 | $4" >> "$LOG_FILE"
}

update_incident_state() {
    component="$1"
    current_state="$2"
    diagnostic="${3:-No diagnostic details}"

    previous_state=$(grep "^$component=" "$STATE_FILE" | cut -d'=' -f2)
    recovery_count=$(grep "^$component=" "$RECOVERY_FILE" | cut -d'=' -f2)

    # HANDLE WARNING AND CRITICAL
    if [ "$current_state" != "NORMAL" ]; then

        sed -i "s/^$component=.*/$component=0/" "$RECOVERY_FILE"

        if [ "$previous_state" = "$current_state" ]; then
            return
        fi

        if [ "$previous_state" = "NORMAL" ]; then
            log_incident "$component" "$current_state" "$component monitoring detected a problem" "$diagnostic"

        elif [ "$previous_state" = "WARNING" ] && [ "$current_state" = "CRITICAL" ]; then
            log_incident "$component" "CRITICAL" "$component incident escalated to critical" "$diagnostic"

        elif [ "$previous_state" = "CRITICAL" ] && [ "$current_state" = "WARNING" ]; then
            log_incident "$component" "WARNING" "$component incident severity decreased" "$diagnostic"
        fi

        sed -i "s/^$component=.*/$component=$current_state/" "$STATE_FILE"
        return
    fi

    # HANDLE RECOVERY
    if [ "$previous_state" != "NORMAL" ]; then

        recovery_count=$((recovery_count + 1))

        sed -i "s/^$component=.*/$component=$recovery_count/" "$RECOVERY_FILE"

        if [ "$recovery_count" -ge 2 ]; then
            log_incident "$component" "RESOLVED" "$component recovery confirmed after two healthy checks"

            sed -i "s/^$component=.*/$component=NORMAL/" "$STATE_FILE"
            sed -i "s/^$component=.*/$component=0/" "$RECOVERY_FILE"

            echo "$component recovery confirmed"
        else
            echo "$component recovery pending: 1 of 2 healthy checks"
        fi
    fi
}

echo "================================"
echo "   INFRAWATCH HTTP CHECK"
echo "================================"

echo ""
echo "Checking website: $url"

http_status=$(curl -s -o /dev/null -w "%{http_code}" -L --max-time 10 "$url")
curl_exit=$?

echo ""
echo "HTTP STATUS: ${http_status:-000}"
echo "CURL EXIT CODE: $curl_exit"

if [ "$curl_exit" -ne 0 ]; then
    echo "CRITICAL: Connection or request failed"
    http_state="CRITICAL"

elif [ "$http_status" -ge 500 ]; then
    echo "CRITICAL: Server error"
    http_state="CRITICAL"

elif [ "$http_status" -ge 400 ]; then
    echo "WARNING: Client error"
    http_state="WARNING"

elif [ "$http_status" -ge 300 ]; then
    echo "WARNING: Redirect response"
    http_state="WARNING"

elif [ "$http_status" -eq 200 ]; then
    echo "NORMAL: Website is healthy"
    http_state="NORMAL"

else
    echo "WARNING: Unexpected HTTP response"
    http_state="WARNING"
fi

diagnostic="URL: $url, HTTP status: ${http_status:-000}, Curl exit code: $curl_exit"

update_incident_state "HTTP" "$http_state" "$diagnostic"
# SAVE HTTP METRICS TO DATABASE

if [ "$curl_exit" -eq 0 ] && [[ "$http_status" =~ ^[0-9]+$ ]]; then
    save_monitoring_data "HTTP" "http_status_code" "$http_status" "$http_state"
else
    save_monitoring_data "HTTP" "http_status_code" 0 "$http_state"
fi

echo ""
echo "================================"
echo "       HTTP CHECK COMPLETE"
echo "================================"
