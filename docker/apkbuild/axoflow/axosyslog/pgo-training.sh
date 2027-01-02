#!/bin/sh
# Run the instrumented syslog-ng of a scratch install with the training
# configuration, so that it writes its profile at exit.
#
# usage: pgo-training.sh <scratch root>

set -eu

root="$1"
here="$(dirname "$(realpath "$0")")"
messages=100000

export SYSLOGNG_PREFIX="$root/usr"
export LD_LIBRARY_PATH="$root/usr/lib"
export PGO_TRAINING_DIR="$root/training"
export PGO_TRAINING_PORT=20514
export PGO_TRAINING_SINK_PORT=20515

mkdir -p "$PGO_TRAINING_DIR"
control="$PGO_TRAINING_DIR/syslog-ng.ctl"

"$root"/usr/sbin/syslog-ng --foreground \
	--cfgfile "$here"/pgo-training.conf \
	--persist-file "$PGO_TRAINING_DIR"/syslog-ng.persist \
	--pidfile "$PGO_TRAINING_DIR"/syslog-ng.pid \
	--control "$control" &
pid=$!

until "$root"/usr/sbin/syslog-ng-ctl healthcheck --control "$control" > /dev/null 2>&1; do
	kill -0 $pid
	sleep 1
done

# one half with octet counting, the other half line by line
for framing in "" --no-framing; do
	"$root"/usr/bin/loggen --inet --stream --dont-parse $framing \
		--read-file "$here"/pgo-samples.log --loop-reading --number $((messages / 4)) \
		--rate 1000000 --active-connections 2 127.0.0.1 $PGO_TRAINING_PORT
done

# loggen only sends the messages: stop when all of them are processed
while true; do
	counted="$("$root"/usr/sbin/syslog-ng-ctl stats prometheus --control "$control" \
		| awk '/^syslogng_metric_1/ { sum += $NF } END { print sum + 0 }')"
	[ "$counted" -ge $messages ] && break
	kill -0 $pid
	sleep 1
done

kill -TERM $pid
wait $pid
