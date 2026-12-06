#!/bin/bash

echo "================================"
echo "   INFRAWATCH PROCESS CHECK"
echo "================================"

echo ""
echo "TOP CPU-CONSUMING PROCESSES"

ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6

echo ""
echo "TOP RAM-CONSUMING PROCESSES"

ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 6

echo ""
echo "PROCESS CHECK COMPLETE"
