
#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_FILE="${STATE_FILE:-$SCRIPT_DIR/incident_state.txt}"
LOG_FILE="$SCRIPT_DIR/incidents.log"

# READ COMPONENT STATES
cpu_state=$(grep '^CPU=' "$STATE_FILE" | cut -d'=' -f2)
ram_state=$(grep '^RAM=' "$STATE_FILE" | cut -d'=' -f2)
disk_state=$(grep '^DISK=' "$STATE_FILE" | cut -d'=' -f2)
network_state=$(grep '^NETWORK=' "$STATE_FILE" | cut -d'=' -f2)
dns_state=$(grep '^DNS=' "$STATE_FILE" | cut -d'=' -f2)
http_state=$(grep '^HTTP=' "$STATE_FILE" | cut -d'=' -f2)

# VALIDATE COMPONENT STATES
validate_state() {
    if [ "$1" = "NORMAL" ] || \
       [ "$1" = "WARNING" ] || \
       [ "$1" = "CRITICAL" ]; then
        return 0
    else
        return 1
    fi
}

# CHECK ALL COMPONENTS
for state in "$cpu_state" "$ram_state" "$disk_state" \
             "$network_state" "$dns_state" "$http_state"; do

    if ! validate_state "$state"; then
        echo "ERROR: Missing or invalid component state detected."
        echo "Diagnosis cannot continue safely."
        exit 1
    fi
done

echo "================================"
echo "      INFRAWATCH DIAGNOSIS"
echo "================================"

echo ""
echo "CURRENT COMPONENT STATES"
echo "CPU: $cpu_state"
echo "RAM: $ram_state"
echo "DISK: $disk_state"
echo "NETWORK: $network_state"
echo "DNS: $dns_state"
echo "HTTP: $http_state"

echo ""
echo "POSSIBLE DIAGNOSES"
echo ""
echo "INCIDENT HISTORY ANALYSIS"

total_incidents=0

for component in CPU RAM DISK NETWORK DNS HTTP; do

    incident_count=$(awk -F' \\| ' -v component="$component" '
    $2 == component && ($3 == "WARNING" || $3 == "CRITICAL") {
        if (active == 0) {
            count++
            active = 1
        }
    }

    $2 == component && $3 == "RESOLVED" {
        active = 0
    }

    END {
        print count+0
    }
' "$LOG_FILE")

    total_incidents=$((total_incidents + incident_count))
    unresolved=$(awk -F' \\| ' -v component="$component" '
        $2 == component && ($3 == "WARNING" || $3 == "CRITICAL") {
            active = 1
        }

        $2 == component && $3 == "RESOLVED" {
            active = 0
        }

        END {
            print active+0
        }
    ' "$LOG_FILE")

    if [ "$unresolved" -eq 1 ]; then
        current_state="${component,,}_state"
        current_value="${!current_state}"
                current_state="${component,,}_state"
        current_value="${!current_state}"

        if [ "$current_value" = "NORMAL" ]; then
            echo "- HISTORY MISMATCH: $component"
            echo "  Current state is NORMAL, but no recovery event is recorded."
            echo "  Recommendation: Verify the recovery logging mechanism."
        else
            echo "- UNRESOLVED HISTORICAL INCIDENT: $component"
            echo "  Current status: $current_value"
            echo "  Recommendation: Investigate whether this incident is still active."
        fi
    fi

    if [ "$incident_count" -ge 2 ]; then
        echo "- RECURRENT INCIDENT: $component"
        echo "  $incident_count warning/critical events found in history."
        case "$component" in
            CPU)
                echo "  Recommendation: Review CPU-intensive processes."
                ;;
            RAM)
                echo "  Recommendation: Investigate memory-consuming processes."
                ;;
            DISK)
                echo "  Recommendation: Investigate repeated storage growth."
                ;;
            NETWORK)
                echo "  Recommendation: Review packet loss and latency history."
                ;;
            DNS)
                echo "  Recommendation: Investigate recurring DNS resolution failures."
                ;;
            HTTP)
                echo "  Recommendation: Review website availability and HTTP errors."
                ;;
        esac
    fi

done

echo ""
echo "INCIDENT HISTORY SUMMARY"
echo "Total incident starts recorded: ${total_incidents:-0}"

# RULE 0: SYSTEM RESOURCE EXHAUSTION
if [ "$cpu_state" = "CRITICAL" ] && \
   [ "$ram_state" = "CRITICAL" ] && \
   [ "$disk_state" = "CRITICAL" ]; then
    echo "- Multiple system resources are critically stressed."
    echo "  Possible system resource exhaustion."
    echo "  Investigate CPU usage, memory consumption and disk capacity."
fi

# RULE 1: CPU AND RAM
if [ "$cpu_state" = "CRITICAL" ] && [ "$ram_state" = "CRITICAL" ] && [ "$disk_state" != "CRITICAL" ]; then
    echo "- Possible common resource pressure."
    echo "  Investigate processes consuming CPU and RAM."
fi

# RULE 2: NETWORK, DNS AND HTTP
if [ "$network_state" = "CRITICAL" ] && \
   [ "$dns_state" = "CRITICAL" ] && \
   [ "$http_state" = "CRITICAL" ]; then
    echo "- Possible network connectivity issue affecting dependent checks."
fi

# RULE 2B: NETWORK CRITICAL
if [ "$network_state" = "CRITICAL" ] && \
   { [ "$dns_state" != "CRITICAL" ] || [ "$http_state" != "CRITICAL" ]; }; then
    echo "- Critical network performance or connectivity problem detected."
    echo "  Investigate packet loss, latency and network connectivity."
fi

# RULE 3: HTTP SERVICE
if [ "$network_state" = "NORMAL" ] && \
   [ "$dns_state" = "NORMAL" ] && \
   [ "$http_state" = "CRITICAL" ]; then
    echo "- Possible HTTP service or website availability problem."
fi

# RULE 4: DNS
if [ "$network_state" = "NORMAL" ] && \
   [ "$dns_state" = "CRITICAL" ]; then
    echo "- Possible DNS resolution or resolver problem."
fi

# RULE 5: CPU AND RAM WARNING
if { [ "$cpu_state" = "WARNING" ] || [ "$cpu_state" = "CRITICAL" ]; } && { [ "$ram_state" = "WARNING" ] || [ "$ram_state" = "CRITICAL" ]; } && ! { [ "$cpu_state" = "CRITICAL" ] && [ "$ram_state" = "CRITICAL" ] && [ "$disk_state" = "CRITICAL" ]; }; then
    echo "- CPU and RAM usage are elevated."
    echo "  Investigate processes consuming system resources."
fi

# RULE 6: CPU WARNING
if [ "$cpu_state" = "WARNING" ] && \
   [ "$ram_state" = "NORMAL" ]; then
    echo "- CPU usage is elevated."
    echo "  Monitor CPU-consuming processes."
fi

# RULE 7: RAM WARNING
if [ "$ram_state" = "WARNING" ] && [ "$cpu_state" = "NORMAL" ]; then
    echo "- RAM usage is elevated."
    echo "  Monitor memory-consuming processes."
fi

# RULE 8: DISK WARNING
if [ "$disk_state" = "WARNING" ]; then
    echo "- Disk usage is elevated."
    echo "  Investigate large files and storage consumption."
fi


# NETWORK WARNING
if [ "$network_state" = "WARNING" ]; then
    echo "- Network performance is degraded."
    echo "  Investigate packet loss and network latency."
fi

# DNS WARNING
if [ "$dns_state" = "WARNING" ]; then
    echo "- DNS service may be experiencing problems."
    echo "  Investigate DNS resolution."
fi

# HTTP WARNING
if [ "$http_state" = "WARNING" ]; then
    echo "- HTTP service is returning an unexpected response."
    echo "  Investigate the website response and server status."
fi

# RULE 5: CPU
if [ "$cpu_state" = "CRITICAL" ] && [ "$ram_state" = "NORMAL" ]; then
    echo "- Critical CPU usage detected. Investigate high-CPU processes."
fi

# RULE 6: RAM
if [ "$ram_state" = "CRITICAL" ] && [ "$cpu_state" = "NORMAL" ]; then
    echo "- Critical RAM usage detected. Investigate memory-consuming processes."
fi

# RULE 7: DISK
if [ "$disk_state" = "CRITICAL" ]; then
    echo "- Critical disk usage detected. Investigate storage consumption."
fi

# RULE 8: HEALTHY SYSTEM
if [ "$cpu_state" = "NORMAL" ] && \
   [ "$ram_state" = "NORMAL" ] && \
   [ "$disk_state" = "NORMAL" ] && \
   [ "$network_state" = "NORMAL" ] && \
   [ "$dns_state" = "NORMAL" ] && \
   [ "$http_state" = "NORMAL" ]; then
    echo "- No critical incidents detected. All monitored components are NORMAL."
fi

echo ""
echo "DIAGNOSIS COMPLETED"
echo "================================"

