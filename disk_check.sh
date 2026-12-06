#!/bin/bash

disk_usage=$(df -h / | awk 'NR==2 {gsub("%","",$5); print $5}')

echo "Current disk usage: $disk_usage%"

if [ "$disk_usage" -gt 90 ]; then
    echo "CRITICAL: Disk usage is above 90%"
elif [ "$disk_usage" -gt 80 ]; then
    echo "WARNING: Disk usage is above 80%"
else
    echo "NORMAL: Disk usage is healthy"
fi
