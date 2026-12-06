#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DB_FILE="$SCRIPT_DIR/infrawatch.db"

save_monitoring_data() {
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    component="$1"
    metric_name="$2"
    metric_value="$3"
    status="$4"

    sqlite3 "$DB_FILE" "
    INSERT INTO monitoring_history
    (timestamp, component, metric_name, metric_value, status)
    VALUES
    ('$timestamp', '$component', '$metric_name', $metric_value, '$status');
    "
}
