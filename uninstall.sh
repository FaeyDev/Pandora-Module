MODDIR=${0%/*}
PROPS="$(awk -F'=' '!/^#/ && NF > 0 {print $1}' $MODDIR/system.prop)"

wait_until_login() {
    # in case of /data encryption is disabled
    while [ "$(getprop sys.boot_completed)" != "1" ]; do
        sleep 1
    done

    # in case of the user unlocked the screen
    until [ -d "/data/data/android" ]; do
        sleep 1
    done
}

grep_prop() {
    local REGEX="s/^$1=//p"
    shift
    local FILES=$@
    FILES='/dev/allprop.prop'
    cat $FILES 2>/dev/null | dos2unix | sed -n "$REGEX" | head -n 1
}

after_boot() {
    wait_until_login
    magiskpolicy --live "allow system_server * * *"
    for prop in $PROPS; do
        resetprop -p --delete "$prop"
    done
    device_config delete activity_manager max_cached_processes
    device_config delete activity_manager max_phantom_processes
    pm clear com.xiaomi.joyose
    pm enable com.xiaomi.joyose/com.xiaomi.joyose.cloud.CloudServerReceiver
    pm enable com.miui.securitycenter/com.miui.apppredict.service.AppPredictService
    pm enable com.miui.securitycenter/com.miui.apppredict.service.AiService
    pm enable com.miui.powerkeeper/com.miui.powerkeeper.feedbackcontrol.abnormallog.ThermalLogService
    pm install-existing --user 0 com.xiaomi.NetworkBoost
    pm install-existing --user 0 com.mediatek.duraspeed
    settings delete global settings_enable_monitor_phantom_procs
}

rm -rf /data/dalvik-cache/*
after_boot &
