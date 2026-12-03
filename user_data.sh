#!/bin/bash
dnf install -y python3-pip amazon-cloudwatch-agent
pip3 install flask

mkdir -p /opt/app /var/log/cloud-log-app
chown ec2-user:ec2-user /var/log/cloud-log-app

cat > /opt/app/app.py << 'PYEOF'
import logging
from flask import Flask, jsonify

LOG_FILE = "/var/log/cloud-log-app/app.log"

logging.basicConfig(
    filename=LOG_FILE,
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
)

app = Flask(__name__)
counts = {"INFO": 0, "WARNING": 0, "ERROR": 0}

PAGE = """<!doctype html>
<html>
<head>
<meta charset='utf-8'>
<meta name='viewport' content='width=device-width, initial-scale=1'>
<title>Cloud Log Monitoring Demo</title>
<style>
body { font-family: Arial, sans-serif; max-width: 860px; margin: 30px auto; padding: 0 16px; background: #f4f6f8; color: #222; }
h1 { font-size: 24px; margin-bottom: 4px; }
.note { background: #fff; border-left: 4px solid #2f6fed; padding: 10px 14px; margin: 14px 0; font-size: 14px; }
.buttons button { padding: 12px 18px; margin: 4px 6px 4px 0; border: 0; border-radius: 6px; color: #fff; font-size: 15px; cursor: pointer; }
.info { background: #2e8b57; }
.warn { background: #d98b00; }
.err { background: #c62828; }
.burst { background: #6a1b1b; }
#msg { margin: 10px 0; font-weight: bold; min-height: 20px; }
.counts { display: flex; gap: 12px; margin: 10px 0; }
.box { background: #fff; padding: 10px 18px; border-radius: 6px; text-align: center; min-width: 90px; }
.box span { display: block; font-size: 26px; font-weight: bold; }
pre { background: #111; color: #d6ffd6; padding: 12px; border-radius: 6px; overflow-x: auto; font-size: 13px; min-height: 120px; }
</style>
</head>
<body>
<h1>Cloud Log Monitoring &amp; Alerting System</h1>
<div>Demo application running on AWS EC2</div>

<div class='note'>
Every button writes a log line on the server. The CloudWatch agent sends the log file to CloudWatch Logs.
A metric filter counts the ERROR lines. If 3 or more errors happen within 1 minute, the alarm goes off,
SNS sends an email, and Lambda saves an incident record in S3. The email usually arrives 2 to 3 minutes after the errors.
</div>

<div class='buttons'>
<button class='info' onclick="act('/generate-info')">Generate INFO</button>
<button class='warn' onclick="act('/generate-warning')">Generate WARNING</button>
<button class='err' onclick="act('/generate-error')">Generate ERROR</button>
<button class='burst' onclick="act('/generate-burst')">Generate 5 ERRORs</button>
</div>
<div id='msg'></div>

<div class='counts'>
<div class='box'>INFO<span id='c-info'>0</span></div>
<div class='box'>WARNING<span id='c-warn'>0</span></div>
<div class='box'>ERROR<span id='c-err'>0</span></div>
</div>

<h3>Latest log lines on the server</h3>
<pre id='logs'>Loading...</pre>

<script>
function act(path) {
  fetch(path).then(function (r) { return r.text(); }).then(function (t) {
    document.getElementById('msg').textContent = t;
    refresh();
  });
}
function refresh() {
  fetch('/api/logs').then(function (r) { return r.json(); }).then(function (d) {
    document.getElementById('c-info').textContent = d.counts.INFO;
    document.getElementById('c-warn').textContent = d.counts.WARNING;
    document.getElementById('c-err').textContent = d.counts.ERROR;
    document.getElementById('logs').textContent = d.lines.length ? d.lines.join('') : 'No log lines yet.';
  });
}
refresh();
setInterval(refresh, 3000);
</script>
</body>
</html>"""


@app.route("/")
def home():
    return PAGE


@app.route("/health")
def health():
    return {"status": "ok"}


@app.route("/generate-info")
def gen_info():
    logging.info("Sample info event: user logged in")
    counts["INFO"] += 1
    return "INFO line written to the log"


@app.route("/generate-warning")
def gen_warning():
    logging.warning("Sample warning event: disk usage is high")
    counts["WARNING"] += 1
    return "WARNING line written to the log"


@app.route("/generate-error")
def gen_error():
    logging.error("Sample error event: database connection failed")
    counts["ERROR"] += 1
    return "ERROR line written to the log"


@app.route("/generate-burst")
def gen_burst():
    for i in range(5):
        logging.error("Sample error event: database connection failed (burst %d)", i + 1)
        counts["ERROR"] += 1
    return "5 ERROR lines written to the log"


@app.route("/api/logs")
def api_logs():
    try:
        with open(LOG_FILE) as f:
            lines = f.readlines()[-15:]
    except FileNotFoundError:
        lines = []
    return jsonify({"counts": counts, "lines": lines})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
PYEOF
chown -R ec2-user:ec2-user /opt/app

cat > /etc/systemd/system/flaskapp.service << 'SVCEOF'
[Unit]
Description=Flask demo app
After=network.target

[Service]
User=ec2-user
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always

[Install]
WantedBy=multi-user.target
SVCEOF

cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << 'CWEOF'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/cloud-log-app/app.log",
            "log_group_name": "${log_group}",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
CWEOF

systemctl daemon-reload
systemctl enable --now flaskapp
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s
