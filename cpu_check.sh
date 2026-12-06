#!/bin/bash

read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < /proc/stat

total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle1=$((idle + iowait))

sleep 1

read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < /proc/stat

total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle2=$((idle + iowait))

total_diff=$((total2 - total1))
idle_diff=$((idle2 - idle1))

cpu_usage=$(awk -v total="$total_diff" -v idle="$idle_diff" 'BEGIN {if (total > 0) printf "%.1f", (total-idle)*100/total; else print "0.0"}')

echo "CPU Usage: $cpu_usage%"

if awk -v cpu="$cpu_usage" 'BEGIN {exit !(cpu > 90)}'; then
    echo "CRITICAL: High CPU usage"
elif awk -v cpu="$cpu_usage" 'BEGIN {exit !(cpu > 80)}'; then
    echo "WARNING: CPU usage is high"
else
    echo "NORMAL: CPU usage is healthy"
fi
