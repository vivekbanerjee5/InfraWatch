#!/bin/bash

memory_usage=$(free | awk '/^Mem:/ {printf "%.0f", (($2-$7)/$2)*100}')

echo "Current RAM usage: $memory_usage%"

if [ "$memory_usage" -gt 90 ]; then
    echo "CRITICAL: RAM usage is above 90%"
elif [ "$memory_usage" -gt 80 ]; then
    echo "WARNING: RAM usage is above 80%"
else
    echo "NORMAL: RAM usage is healthy"
fi

