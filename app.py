from flask import Flask, jsonify, render_template
import sqlite3
import os
import subprocess
from datetime import datetime, timedelta

app = Flask(__name__)

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DB_FILE = os.environ.get("DB_FILE", os.path.join(SCRIPT_DIR, "infrawatch.db"))
LOG_FILE = os.path.join(SCRIPT_DIR, "incidents.log")
DIAGNOSIS_FILE = os.path.join(SCRIPT_DIR, "diagnosis.sh")


def get_db_connection():
    conn = sqlite3.connect(DB_FILE)
    conn.row_factory = sqlite3.Row
    return conn


def initialize_demo_environment():
    """Create demonstration data only when the hosted environment is empty."""

    os.makedirs(os.path.dirname(DB_FILE), exist_ok=True)

    conn = get_db_connection()

    conn.execute("""
        CREATE TABLE IF NOT EXISTS monitoring_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT,
            component TEXT,
            metric_value REAL,
            status TEXT,
            metric_name TEXT
        )
    """)

    row_count = conn.execute(
        "SELECT COUNT(*) FROM monitoring_history"
    ).fetchone()[0]

    if row_count == 0:
        cpu_values = [12, 15, 18, 14, 20, 17, 22, 19, 16, 14, 18, 15]
        ram_values = [40, 41, 42, 42, 43, 44, 43, 45, 44, 43, 42, 42]
        disk_values = [35, 35, 35, 36, 36, 36, 36, 37, 37, 37, 37, 37]
        latency_values = [18, 20, 17, 22, 19, 21, 18, 16, 20, 19, 17, 18]

        for i in range(12):
            timestamp = (
                datetime.now() - timedelta(minutes=(11 - i) * 5)
            ).strftime("%Y-%m-%d %H:%M:%S")

            records = [
                ("CPU", cpu_values[i], "NORMAL", "cpu_usage_percent"),
                ("RAM", ram_values[i], "NORMAL", "ram_usage_percent"),
                ("DISK", disk_values[i], "NORMAL", "disk_usage_percent"),
                ("NETWORK", 0, "NORMAL", "packet_loss_percent"),
                ("NETWORK", latency_values[i], "NORMAL", "average_latency_ms"),
                ("DNS", 1, "NORMAL", "resolution_success"),
                ("HTTP", 200, "NORMAL", "http_status_code"),
            ]

            for component, value, status, metric_name in records:
                conn.execute("""
                    INSERT INTO monitoring_history
                    (timestamp, component, metric_value, status, metric_name)
                    VALUES (?, ?, ?, ?, ?)
                """, (timestamp, component, value, status, metric_name))

        conn.commit()

    conn.close()

    # Create demonstration component states if missing.
    state_file = os.path.join(SCRIPT_DIR, "incident_state.txt")

    if not os.path.exists(state_file):
        with open(state_file, "w") as file:
            file.write(
                "CPU=NORMAL\n"
                "RAM=NORMAL\n"
                "DISK=NORMAL\n"
                "NETWORK=NORMAL\n"
                "DNS=NORMAL\n"
                "HTTP=NORMAL\n"
            )

    # Create a small, resolved demonstration incident history if missing.
    if not os.path.exists(LOG_FILE):
        now = datetime.now()

        with open(LOG_FILE, "w") as file:
            file.write(
                f"{(now - timedelta(hours=2)).strftime('%Y-%m-%d %H:%M:%S')} "
                "| CPU | WARNING | Demo CPU warning | Demonstration event\n"
            )
            file.write(
                f"{(now - timedelta(hours=1, minutes=55)).strftime('%Y-%m-%d %H:%M:%S')} "
                "| CPU | RESOLVED | Demo CPU recovered | Demonstration recovery\n"
            )


# Initialise database and runtime files when the application starts.
initialize_demo_environment()


@app.route("/")
def dashboard():
    return render_template("index.html")


@app.route("/api/status", methods=["GET"])
def get_status():
    conn = get_db_connection()

    rows = conn.execute("""
        SELECT component, metric_name, metric_value, status, timestamp
        FROM monitoring_history
        WHERE id IN (
            SELECT MAX(id)
            FROM monitoring_history
            GROUP BY component
        )
        ORDER BY component
    """).fetchall()

    conn.close()

    result = {}

    for row in rows:
        result[row["component"]] = {
            "metric_name": row["metric_name"],
            "metric_value": row["metric_value"],
            "status": row["status"],
            "timestamp": row["timestamp"]
        }

    return jsonify(result)


@app.route("/api/history", methods=["GET"])
def get_history():
    conn = get_db_connection()

    rows = conn.execute("""
        SELECT timestamp, component, metric_name, metric_value, status
        FROM monitoring_history
        WHERE component IN ('CPU', 'RAM', 'DISK', 'NETWORK')
        ORDER BY id DESC
        LIMIT 100
    """).fetchall()

    conn.close()

    result = []

    for row in rows:
        result.append({
            "timestamp": row["timestamp"],
            "component": row["component"],
            "metric_name": row["metric_name"],
            "metric_value": row["metric_value"],
            "status": row["status"]
        })

    return jsonify(result)


@app.route("/api/incidents", methods=["GET"])
def get_incidents():
    if not os.path.exists(LOG_FILE):
        return jsonify([])

    with open(LOG_FILE, "r") as file:
        lines = file.readlines()

    return jsonify([
        line.strip()
        for line in reversed(lines)
        if line.strip()
    ])


@app.route("/api/diagnosis", methods=["GET"])
def get_diagnosis():
    if not os.path.exists(DIAGNOSIS_FILE):
        return jsonify({
            "success": False,
            "output": "Diagnosis script not found."
        }), 404

    try:
        process = subprocess.run(
            ["bash", DIAGNOSIS_FILE],
            cwd=SCRIPT_DIR,
            capture_output=True,
            text=True,
            timeout=10
        )

        if process.returncode != 0:
            return jsonify({
                "success": False,
                "output": process.stdout,
                "error": process.stderr or "Diagnosis execution failed."
            }), 500

        return jsonify({
            "success": True,
            "output": process.stdout
        })

    except subprocess.TimeoutExpired:
        return jsonify({
            "success": False,
            "output": "Diagnosis script timed out."
        }), 504

    except Exception as error:
        return jsonify({
            "success": False,
            "output": str(error)
        }), 500


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
