#!/bin/bash

target="8.8.8.8"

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
echo "   INFRAWATCH NETWORK CHECK"
echo "================================"

echo ""
echo "Checking connectivity to $target..."

ping_output=$(ping -c 4 -W 2 "$target" 2>&1)

echo "$ping_output"

packet_loss=$(echo "$ping_output" | grep "packet loss" | awk -F',' '{print $3}' | awk '{print $1}' | tr -d '%')
avg_latency=$(echo "$ping_output" | awk -F'/' '/^rtt/ {print $5}')

echo ""
echo "PACKET LOSS: ${packet_loss:-100}%"

packet_state="NORMAL"
latency_state="NORMAL"

# PACKET LOSS CHECK
if [ -z "$packet_loss" ]; then
    echo "CRITICAL: Unable to determine packet loss"
    packet_state="CRITICAL"

elif [ "$packet_loss" -gt 20 ]; then
    echo "CRITICAL: High packet loss"
    packet_state="CRITICAL"

elif [ "$packet_loss" -gt 0 ]; then
    echo "WARNING: Packet loss detected"
    packet_state="WARNING"

else
    echo "NORMAL: No packet loss"
fi

echo ""

# LATENCY CHECK
if [ -z "$avg_latency" ]; then
    echo "Average latency: N/A"
    echo "CRITICAL: Unable to measure latency"
    latency_state="CRITICAL"

elif awk -v latency="$avg_latency" 'BEGIN {exit !(latency > 200)}'; then
    echo "Average latency: ${avg_latency} ms"
    echo "CRITICAL: High latency"
    latency_state="CRITICAL"

elif awk -v latency="$avg_latency" 'BEGIN {exit !(latency > 100)}'; then
    echo "Average latency: ${avg_latency} ms"
    echo "WARNING: Latency is elevated"
    latency_state="WARNING"

else
    echo "Average latency: ${avg_latency} ms"
    echo "NORMAL: Latency is healthy"
fi

# COMBINE NETWORK STATES
if [ "$packet_state" = "CRITICAL" ] || [ "$latency_state" = "CRITICAL" ]; then
    network_state="CRITICAL"

elif [ "$packet_state" = "WARNING" ] || [ "$latency_state" = "WARNING" ]; then
    network_state="WARNING"

else
    network_state="NORMAL"
fi

diagnostic="Packet loss: ${packet_loss:-N/A}%, Average latency: ${avg_latency:-N/A} ms"

update_incident_state "NETWORK" "$network_state" "$diagnostic"
# SAVE NETWORK METRICS TO DATABASE

if [ -n "$packet_loss" ]; then
    save_monitoring_data "NETWORK" "packet_loss_percent" "$packet_loss" "$packet_state"
fi

if [ -n "$avg_latency" ]; then
    save_monitoring_data "NETWORK" "average_latency_ms" "$avg_latency" "$latency_state"
fi

echo ""
echo "FINAL NETWORK STATUS: $network_state"
echo ""
echo "================================"
echo "      NETWORK CHECK COMPLETE"
echo "================================"
