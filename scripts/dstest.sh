#!/system/bin/sh
DS=/data/local/tmp/droidspaces
echo "== sysvipc proc =="
$DS --name=ds-test run -- ls /proc/sysvipc
echo "== ipcs =="
$DS --name=ds-test run -- ipcs -m
echo "== shm test =="
$DS --name=ds-test run -- sh -c 'ipcmk -M 4096 && ipcs -m | tail -2 && ipcrm -m $(ipcs -m | awk "/0x/{print \$2; exit}") 2>/dev/null; echo shm_ok'
echo "== mqueue =="
$DS --name=ds-test run -- ls /dev/mqueue
