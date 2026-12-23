#!/usr/bin/env bash
# Stage 8: health report every 15 minutes, backup report every morning.
set -euo pipefail
cd "$(dirname "$0")/../.."
install -m 755 scripts/system-monitor.sh scripts/backup-report.sh /usr/local/sbin/
install -m 644 configurations/monitoring/lab-reports.cron /etc/cron.d/lab-reports
install -m 644 configurations/monitoring/lab-reports.logrotate /etc/logrotate.d/lab-reports
logrotate -d /etc/logrotate.d/lab-reports 2>&1 | grep -i error && exit 1
system-monitor.sh || true
echo; backup-report.sh || true
