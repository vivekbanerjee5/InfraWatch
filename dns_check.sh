#!/bin/bash

domain="google.com"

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
echo "    INFRAWATCH DNS CHECK"
echo "================================"

echo ""
echo "Checking DNS for $domain..."

result=$(getent hosts "$domain")

if [ -z "$result" ]; then
    echo "CRITICAL: DNS resolution failed for $domain"

    diagnostic="Domain: $domain, DNS resolution failed"

    update_incident_state "DNS" "CRITICAL" "$diagnostic"

    dns_status=0
    dns_state="CRITICAL"

else
    echo "NORMAL: DNS resolution successful"
    echo "$result"

    diagnostic="Domain: $domain, DNS resolution successful"

    update_incident_state "DNS" "NORMAL" "$diagnostic"

    dns_status=1
    dns_state="NORMAL"
fi

save_monitoring_data "DNS" "resolution_success" "$dns_status" "$dns_state"

echo ""
echo "================================"
echo "       DNS CHECK COMPLETE"
echo "================================"
