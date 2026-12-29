#!/system/bin/sh
# Carbon Recovery (sm8550: dm1q/dm3q) - Wrapper to run de_keyinstall via GZL3 bootstrap linker64 + libicu_stub.so.
# Args are forwarded to de_keyinstall (e.g. a PIN/password, or no args for DE + empty-LSKF CE).

SYS=/decrypt
LK="$SYS/system/bin/bootstrap/linker64"
LIBS="$SYS/system/lib64/bootstrap:$SYS/system/lib64:/decrypt_se/lib64:/vendor/lib64:/vendor/lib64/hw"
if [ -e "$LK" ]; then
    [ -e /system/lib64/libicu_stub.so ] && export LD_PRELOAD=/system/lib64/libicu_stub.so || unset LD_PRELOAD
    export LD_LIBRARY_PATH="$LIBS"
    export ANDROID_DATA=/data
    export ANDROID_ROOT=/system
    exec "$LK" /system/bin/de_keyinstall "$@"
else
    exec /system/bin/de_keyinstall "$@"
fi
