MODDIR=${0%/*}
MODULE_DIR="/sys/module"
TMPDIR="/dev/mount_lib"

chcon "u:object_r:lmkd_exec:s0" "$MODDIR/system/bin/lmkd"

if [ -d /data/adb/modules/FEASHelper ]; then
    touch /data/adb/modules/FEASHelper/disable
fi

[ ! -d "$MODULE_DIR/zram" ] && insmod $MODDIR/kernel_modules/zram.ko
if [ -f /odm/etc/power_app_cfg.xml ]; then
    mount --bind $MODDIR/system/vendor/etc/power_app_cfg.xml /odm/etc/power_app_cfg.xml
    restorecon /odm/etc/power_app_cfg.xml
    mount --bind $MODDIR/system/vendor/etc/powercontable.xml /odm/etc/powercontable.xml
    restorecon /odm/etc/powercontable.xml
    mount --bind $MODDIR/system/vendor/etc/powerscntbl.xml /odm/etc/powerscntbl.xml
    restorecon /odm/etc/powerscntbl.xml
fi

if [ -f /system_ext/lib64/libmigui.so ]; then
    if [ "$(getprop ro.hardware)" == "qcom" ]; then
        insmod $MODDIR/kernel_modules/perfmgr.ko
        mkdir -p $TMPDIR

        sed 's?ro.product.product.name?ro.product.prodcut.name?' \
            /system_ext/lib64/libmigui.so \
            >$TMPDIR/libmigui.so
        mount --bind "$TMPDIR/libmigui.so" "/system_ext/lib64/libmigui.so"

        restorecon /system_ext/lib64/libmigui.so
        resetprop ro.product.prodcut.name diting
    else
        insmod $MODDIR/kernel_modules/perfmgr_mtk.ko
        chcon -R u:object_r:sysfs_mtk_fpsgo:s0 /sys/module/perfmgr_mtk/parameters
    fi
fi
