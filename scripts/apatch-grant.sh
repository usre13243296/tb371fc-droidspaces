#!/system/bin/sh
# APatch package_config only. The recommended one-shot setup is
# scripts/apatch-anland-setup.sh, which also installs the socket SELinux rule.
# Both apps must use the magisk context; untrusted_app causes Anland
# "Socket Not Found" because it cannot reach /data/local/Droidspaces/Net/.
F=/data/adb/ap/package_config
cat > $F <<'EOF'
pkg,exclude,allow,uid,to_uid,sctx
com.anland.consumer,0,1,10277,0,u:r:magisk:s0
com.droidspaces.app,0,1,10275,0,u:r:magisk:s0
EOF
chmod 600 $F
chown root:root $F
cat $F
