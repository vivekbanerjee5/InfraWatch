#!/bin/bash

echo "================================"
echo "     INFRAWATCH SERVER REPORT"
echo "================================"

echo ""
echo "DATE AND TIME:"
date

echo ""
echo "SYSTEM UPTIME:"
uptime

echo ""
echo "MEMORY USAGE:"
free -h

echo ""
echo "DISK USAGE:"
df -h /

echo ""
echo "TOP CPU PROCESSES:"
ps aux --sort=-%cpu | head

echo ""
echo "REPORT COMPLETED"
