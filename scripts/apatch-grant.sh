#!/system/bin/sh
F=/data/adb/ap/package_config
cat > $F <<'EOF'
pkg,exclude,allow,uid,to_uid,sctx
com.anland.consumer,0,1,10277,0,u:r:untrusted_app:s0
com.droidspaces.app,0,1,10275,0,u:r:untrusted_app:s0
EOF
chmod 600 $F
chown root:root $F
cat $F