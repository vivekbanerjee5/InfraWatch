from flask import Flask, jsonify, render_template
import sqlite3
import os
import subprocess

app = Flask(__name__)

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DB_FILE = os.path.join(SCRIPT_DIR, "infrawatch.db")
LOG_FILE = os.path.join(SCRIPT_DIR, "incidents.log")
DIAGNOSIS_FILE = os.path.join(SCRIPT_DIR, "diagnosis.sh")


def get_db_connection():
    conn = sqlite3.connect(DB_FILE)
    conn.row_factory = sqlite3.Row
    return conn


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
    app.run(host="0.0.0.0", port=5000, debug=False)
