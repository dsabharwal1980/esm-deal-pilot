# rec.sh <dir> : captures frames until <dir>/STOP exists; frame names carry the capture time in ms
D=$1; mkdir -p $D; rm -f $D/STOP
while [ ! -f $D/STOP ]; do T=$(date +%s%3N); playwright-cli screenshot --filename=$D/f_$T.png >/dev/null 2>&1; done
