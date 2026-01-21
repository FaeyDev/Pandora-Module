[ ! -f "$MODPATH"/kernel_modules/zram.ko ] && abort "Unzip failed!"

if [ -d /data/adb/modules/FEASHelper ]; then
    touch /data/adb/modules/FEASHelper/disable
fi

set_perm_recursive $MODPATH 0 0 0755 0644
set_perm $MODPATH/bin/sqlite3 0 0 0755
/system/bin/chcon u:object_r:lmkd_exec:s0 "$MODPATH/system/bin/lmkd"
/system/bin/chcon -R "u:object_r:vendor_configs_file:s0" "$MODPATH/system/vendor/etc/"
/system/bin/chown root:shell "$MODPATH/system/bin/lmkd"
/system/bin/chmod 755 "$MODPATH/system/bin/lmkd"

if [ -n "$(which magisk)" ]; then
    magiskpolicy --live "allow system_server * * *"
    magisk --sqlite "insert or replace into settings values ('mnt_ns', 0)"
else
    /data/adb/ksud sepolicy patch "allow system_server * * *"
fi

BRAND="$(getprop ro.product.brand)"
if [ $BRAND == "OnePlus" ]; then
    cat $MODPATH/coloros.prop >>$MODPATH/system.prop
elif [ $BRAND == "Xiaomi" ] || [ $BRAND == "Redmi" ]; then
    cat $MODPATH/miui.prop >>$MODPATH/system.prop
fi
rm -rf $MODPATH/coloros.prop $MODPATH/miui.prop

if [ "$(getprop ro.hardware)" == "qcom" ]; then
    rm -rf $MODPATH/config/booster_config_mtk.json $MODPATH/system/vendor/etc/powercontable.xml
    rm -rf $MODPATH/kernel_modules/perfmgr_mtk.ko $MODPATH/kernel_modules/mtk_fpsgo.ko
    rm -rf $MODPATH/kernel_modules/cpufreq_sugov_ext.ko $MODPATH/kernel_modules/mtk_core_ctl.ko
    rm -rf $MODPATH/kernel_modules/scheduler.ko $MODPATH/kernel_modules/mtk_perf_ioctl.ko
    rm -rf $MODPATH/kernel_modules/task_turbo.ko $MODPATH/system/vendor/etc/powerscntbl.xml
else
    rm -rf $MODPATH/kernel_modules/perfmgr.ko $MODPATH/config/booster_config_qti.json
    rm -rf $MODPATH/system/vendor/etc/perf/
fi

if [ ! -f /system_ext/lib64/libmigui.so ]; then
    rm -rf $MODPATH/kernel_modules/perfmgr.ko $MODPATH/kernel_modules/perfmgr_mtk.ko $MODPATH/config/
fi

device_config put activity_manager max_cached_processes 65535
device_config put activity_manager max_phantom_processes 65535
