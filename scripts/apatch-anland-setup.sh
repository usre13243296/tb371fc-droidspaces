#!/system/bin/sh
F=/data/adb/ap/package_config
cat > $F <<'EOF'
pkg,exclude,allow,uid,to_uid,sctx
com.anland.consumer,0,1,10277,0,u:r:magisk:s0
com.droidspaces.app,0,1,10275,0,u:r:magisk:s0
EOF
chmod 600 $F; chown root:root $F
M=/data/adb/modules/anland-apatch-sock
mkdir -p $M
cat > $M/module.prop <<'EOF'
id=anland-apatch-sock
name=Anland socket access (APatch)
version=v1
versionCode=1
author=local
description=Allows untrusted_app to read/write unix sockets created by the magisk-context Anland root helper
EOF
cat > $M/sepolicy.rule <<'EOF'
# Anland on APatch/KernelPatch: root helpers run in the magisk domain (sctx
# u:r:magisk:s0), the app is untrusted_app and reads the socketpair they pass.
allow untrusted_app magisk unix_stream_socket { read write }
EOF
chmod 644 $M/module.prop $M/sepolicy.rule
cat $F; ls -l $M