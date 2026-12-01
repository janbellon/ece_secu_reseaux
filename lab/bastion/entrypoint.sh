#!/bin/sh
set -e
ssh-keygen -A
rm -f /var/run/rsyslogd.pid
rsyslogd
exec /usr/sbin/sshd -D
