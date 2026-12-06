
#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$SCRIPT_DIR/incidents.log"
STATE_FILE="$SCRIPT_DIR/incident_state.txt"
RECOVERY_FILE="$SCRIPT_DIR/recovery_state.txt"
source "$SCRIPT_DIR/database.sh"

# INCIDENT LOGGING
log_incident() {
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    component="$1"
    severity="$2"
    message="$3"
    diagnostic="$4"

    echo "$timestamp | $component | $severity | $message | $diagnostic" >> "$LOG_FILE"
}

# INCIDENT STATE MANAGEMENT

update_incident_state() {
    component="$1"
    current_state="$2"
    diagnostic="${3:-No diagnostic details}"

    previous_state=$(grep "^$component=" "$STATE_FILE" | cut -d'=' -f2)

    # HANDLE NON-NORMAL STATES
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

    # HANDLE NORMAL STATE
    if [ "$previous_state" != "NORMAL" ]; then
        verify_recovery "$component" "$current_state"
    fi
}

# RECOVERY VERIFICATION
verify_recovery() {
    component="$1"
    current_state="$2"

    previous_state=$(grep "^$component=" "$STATE_FILE" | cut -d'=' -f2)
    recovery_count=$(grep "^$component=" "$RECOVERY_FILE" | cut -d'=' -f2)
    # RESET COUNTER IF COMPONENT IS NOT NORMAL
    if [ "$current_state" != "NORMAL" ]; then
        sed -i "s/^$component=.*/$component=0/" "$RECOVERY_FILE"
        return
    fi

    # INCREMENT RECOVERY COUNTER
    recovery_count=$((recovery_count + 1))

    sed -i "s/^$component=.*/$component=$recovery_count/" "$RECOVERY_FILE"

    # CONFIRM RECOVERY AFTER TWO HEALTHY CHECKS
    if [ "$recovery_count" -ge 2 ]; then
        log_incident "$component" "RESOLVED" "$component recovery confirmed after two healthy checks"

        sed -i "s/^$component=.*/$component=NORMAL/" "$STATE_FILE"
        sed -i "s/^$component=.*/$component=0/" "$RECOVERY_FILE"

        echo "$component recovery confirmed"
    else
        echo "$component recovery pending: 1 of 2 healthy checks"
    fi
}



echo "================================"
echo "       INFRAWATCH REPORT"
echo "================================"

# CPU MONITORING
echo ""
echo "CPU MONITORING"

read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < /proc/stat
total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle1=$((idle + iowait))

sleep 1

read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < /proc/stat
total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle2=$((idle + iowait))

total_diff=$((total2 - total1))
idle_diff=$((idle2 - idle1))

cpu_usage=$(awk -v t="$total_diff" -v i="$idle_diff" 'BEGIN {if(t>0) printf "%.1f", (t-i)*100/t; else print "0.0"}')

echo "CPU Usage: $cpu_usage%"

if awk -v c="$cpu_usage" 'BEGIN {exit !(c>90)}'; then
    echo "CRITICAL: High CPU usage"

top_cpu_process=$(ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 2 | tail -n 1)

update_incident_state "CPU" "CRITICAL" "Top process: $top_cpu_process"
save_monitoring_data "CPU" "cpu_usage_percent" "$cpu_usage" "CRITICAL"

    echo ""
    echo "CPU DIAGNOSTIC REPORT"
    echo "Top CPU-consuming processes:"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6

elif awk -v c="$cpu_usage" 'BEGIN {exit !(c>80)}'; then
    echo "WARNING: CPU usage is high"

top_cpu_process=$(ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 2 | tail -n 1)

update_incident_state "CPU" "WARNING" "Top process: $top_cpu_process"
save_monitoring_data "CPU" "cpu_usage_percent" "$cpu_usage" "WARNING"

    echo ""
    echo "CPU DIAGNOSTIC REPORT"
    echo "Top CPU-consuming processes:"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6

else
    echo "NORMAL: CPU usage is healthy"
save_monitoring_data "CPU" "cpu_usage_percent" "$cpu_usage" "NORMAL"    update_incident_state "CPU" "NORMAL"

fi

# RAM MONITORING
echo ""
echo "RAM MONITORING"

memory_usage=$(free | awk '/^Mem:/ {printf "%.0f", (($2-$7)/$2)*100}')

echo "RAM Usage: $memory_usage%"

if [ "$memory_usage" -gt 90 ]; then
    echo "CRITICAL: High RAM usage"

top_ram_process=$(ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 2 | tail -n 1)

update_incident_state "RAM" "CRITICAL" "Top process: $top_ram_process"
save_monitoring_data "RAM" "ram_usage_percent" "$memory_usage" "CRITICAL"
    echo ""
    echo "RAM DIAGNOSTIC REPORT"
    echo "Top RAM-consuming processes:"
    ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 6

elif [ "$memory_usage" -gt 80 ]; then
    echo "WARNING: RAM usage is high"

top_ram_process=$(ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 2 | tail -n 1)

update_incident_state "RAM" "WARNING" "Top process: $top_ram_process"
save_monitoring_data "RAM" "ram_usage_percent" "$memory_usage" "WARNING"
    echo ""
    echo "RAM DIAGNOSTIC REPORT"
    echo "Top RAM-consuming processes:"
    ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 6

else
    echo "NORMAL: RAM usage is healthy"
    update_incident_state "RAM" "NORMAL"
save_monitoring_data "RAM" "ram_usage_percent" "$memory_usage" "NORMAL"
fi

# DISK MONITORING
echo ""
echo "DISK MONITORING"

disk_usage=$(df -h / | awk 'NR==2 {gsub("%","",$5); print $5}')

echo "Disk Usage: $disk_usage%"

if [ "$disk_usage" -gt 90 ]; then
    echo "CRITICAL: High disk usage"
    update_incident_state "DISK" "CRITICAL"
save_monitoring_data "DISK" "disk_usage_percent" "$disk_usage" "CRITICAL"
elif [ "$disk_usage" -gt 80 ]; then
    echo "WARNING: Disk usage is high"
    update_incident_state "DISK" "WARNING"
save_monitoring_data "DISK" "disk_usage_percent" "$disk_usage" "WARNING"
else
    echo "NORMAL: Disk usage is healthy"
    update_incident_state "DISK" "NORMAL"
save_monitoring_data "DISK" "disk_usage_percent" "$disk_usage" "NORMAL"
fi

# NETWORK MONITORING
echo ""
"$SCRIPT_DIR/network_check.sh"

# DNS MONITORING
echo ""
"$SCRIPT_DIR/dns_check.sh"

# HTTP MONITORING
echo ""
"$SCRIPT_DIR/http_check.sh"

# PROCESS MONITORING
echo ""
"$SCRIPT_DIR/process_check.sh"

echo ""
echo "================================"
echo "     MONITORING COMPLETED"
echo "================================"
