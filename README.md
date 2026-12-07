# InfraWatch
### Infrastructure Monitoring & Incident Analysis

## Dashboard Preview

![InfraWatch Dashboard](screenshots/dashboard.png)

InfraWatch is a Linux-based infrastructure monitoring and incident analysis project built using Bash, Python, Flask and SQLite.

It monitors system resources and network services, records incidents, maintains monitoring history, and provides a web dashboard for visualizing system health and diagnosing potential problems.

## Live Dashboard

🌐 **Live Demo:** https://YOUR-RENDER-URL.onrender.com

> Note: The free hosting service may take a little time to wake up after inactivity.

## Features

### 1. System Monitoring
- CPU usage monitoring
- RAM usage monitoring
- Disk utilization monitoring
- Process monitoring

### 2. Network Monitoring
- Network connectivity checks
- Packet loss monitoring
- Network latency measurement
- DNS resolution checks
- HTTP response monitoring

### 3. Incident Management
- Automatic incident logging when monitoring scripts detect problems
- NORMAL, WARNING and CRITICAL severity states
- Incident escalation tracking
- Recovery verification using consecutive healthy checks
- Incident history and recurrence analysis

### 4. Historical Monitoring
- SQLite database for storing monitoring records
- Historical metric values and timestamps
- Component health information
- Historical data retrieval through REST APIs

### 5. Automated Diagnosis
- Analysis of current component states
- Detection of multiple possible infrastructure problems
- Historical incident analysis
- Detection of recurring incidents
- Identification of missing recovery records
- Diagnostic recommendations

### 6. Web Dashboard
- Six component health indicators
- CPU, RAM and disk monitoring charts
- Network latency and packet loss charts
- Incident history
- Component and severity filters
- Diagnosis results
- Automatic dashboard refresh every 30 seconds

## Technology Stack

| Technology | Purpose |
|---|---|
| Bash | Linux monitoring scripts |
| Python | Backend application |
| Flask | REST API and web server |
| SQLite | Monitoring history database |
| HTML, CSS, JavaScript | Dashboard interface |
| Chart.js | Monitoring visualizations |
| Docker | Application containerization |
| Docker Compose | Container management |
| Linux / Ubuntu | Monitoring environment |

## Architecture

```text
Linux Environment
       |
       v
Bash Monitoring Scripts
       |
       +---- CPU / RAM / Disk
       |
       +---- Network / DNS / HTTP
       |
       +---- Process Monitoring
       |
       v
Incident Logging
       |
       +---- incidents.log
       +---- incident_state.txt
       +---- recovery_state.txt
       |
       v
SQLite Database
       |
       v
Python + Flask Backend
       |
       +---- Status API
       +---- History API
       +---- Incidents API
       +---- Diagnosis API
       |
       v
Interactive Web Dashboard
```

## Project Structure

```text
infrawatch/
|
|-- app.py
|-- requirements.txt
|-- Dockerfile
|-- compose.yaml
|-- .dockerignore
|
|-- infrawatch.sh
|-- cpu_check.sh
|-- ram_check.sh
|-- disk_check.sh
|-- network_check.sh
|-- dns_check.sh
|-- http_check.sh
|-- process_check.sh
|-- database.sh
|-- diagnosis.sh
|
|-- infrawatch.db
|-- incidents.log
|-- incident_state.txt
|-- recovery_state.txt
|-- health_report.txt
|
|-- templates/
|   |-- index.html
|
|-- static/
```

## Monitoring Severity

InfraWatch uses three severity levels:

| Status | Meaning |
|---|---|
| NORMAL | Metric is within the configured limits |
| WARNING | Metric has crossed the warning threshold |
| CRITICAL | Metric has crossed the critical threshold |

For CPU, RAM and disk monitoring, the configured thresholds are:

- Above 80%: WARNING
- Above 90%: CRITICAL

Network monitoring also evaluates latency and packet loss using configured thresholds.

## REST API Endpoints

The Flask backend provides the following endpoints:

| Endpoint | Method | Description |
|---|---|---|
| `/` | GET | Opens the dashboard |
| `/api/status` | GET | Returns the latest component monitoring status |
| `/api/history` | GET | Returns historical monitoring records |
| `/api/incidents` | GET | Returns incident log entries |
| `/api/diagnosis` | GET | Executes the diagnosis script and returns its output |

Example:

```bash
curl http://localhost:5000/api/status
```

## Installation and Usage

### Option 1: Run using Docker

**Prerequisites**
- Docker Desktop or Docker Engine
- Docker Compose

Clone the repository:

```bash
git clone YOUR_GITHUB_REPOSITORY_URL
cd infrawatch
```

Build and start the application:

```bash
docker compose up -d --build
```

Open the dashboard:

```text
http://localhost:5000
```

Check container status:

```bash
docker compose ps
```

View application logs:

```bash
docker compose logs -f
```

Stop the application:

```bash
docker compose down
```

The SQLite database and incident/state files are mounted from the project directory so their data persists across container recreation.

### Option 2: Run locally on Ubuntu

Create a virtual environment:

```bash
python3 -m venv venv
source venv/bin/activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Start the Flask application:

```bash
python app.py
```

Open:

```text
http://localhost:5000
```

## Database

InfraWatch uses SQLite to maintain monitoring history.

The `monitoring_history` table stores:

- Record ID
- Timestamp
- Component
- Metric value
- Component status
- Metric name

This allows the application to retrieve and display historical monitoring information.

## Docker Deployment

The application is containerized using a Python 3.14 slim base image.

The Docker configuration installs the required Linux utilities and Python dependencies.

Docker Compose:
- Builds the application image.
- Exposes port 5000.
- Mounts persistent database and incident files.
- Restarts the container unless explicitly stopped.

## Current Limitations

- Monitoring scripts are not yet scheduled to execute automatically by the Flask application.
- The Dockerized dashboard currently reads existing monitoring records; it does not automatically monitor the complete Windows/WSL host.
- Monitoring from inside the container measures the container environment rather than the full host environment.
- The application is currently intended as a learning and demonstration project, not a production monitoring platform.
- Recovery verification and incident-analysis edge cases still need additional functional testing.

## Future Improvements

- Automated monitoring execution and scheduling
- Host-level monitoring integration
- Email or notification-based incident alerts
- More advanced incident correlation
- Improved historical trend analysis
- Cloud deployment
- Authentication and access control
- Production-grade application server and deployment configuration

## Project Objective

The objective of InfraWatch is to understand practical infrastructure monitoring, Linux administration, incident management, troubleshooting, database integration, REST API development and containerization.

The project is being developed incrementally, with an emphasis on understanding the underlying technologies and implementing practical infrastructure-related functionality.

---

**Project:** InfraWatch — Infrastructure Monitoring & Incident Analysis

**Status:** Dockerized dashboard and API operational; further development in progress.
