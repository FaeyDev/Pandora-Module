MODDIR=${0%/*}

. $MODDIR/utils.sh

init_node_mtk() {
    set_governor schedutil

    lock_val "0" /sys/kernel/ged/hal/fastdvfs_mode
    mask_val "0" /sys/kernel/ged/hal/custom_upbound_gpu_freq
    mask_val "0" /sys/module/mtk_core_ctl/policy_enable
    mask_val "0" /sys/kernel/fpsgo/fbt/switch_idleprefer
    mask_val "0" /sys/module/mtk_fpsgo/parameters/boost_affinity

    mask_val "0" /sys/devices/platform/utos/tzdriver_current_mode
    mask_val "0" /sys/class/thermal/thermal_message/tzdriver_current_mode

    stop power-hal-1-0 && start power-hal-1-0
    stop aee.log-1-1
    stop vendor_tcpdump
    stop emdlogger
    stop consyslogger
    stop mobile_log_d
    stop wifi_dump
    stop bt_dump
}

init_node_qcom() {
    set_governor walt

    BUS_DIR="/sys/devices/system/cpu/bus_dcvs"
    lock_val_in_path "2147483647" "$BUS_DIR" "max_freq"
    lock_val_in_path "0" "$BUS_DIR" "min_freq"
    lock_val_in_path "1056000" "$BUS_DIR/L3" "min_freq"
    lock_val_in_path "1478400" "$BUS_DIR/L3" "boost_freq"
    lock_val_in_path "600000" "$BUS_DIR/LLCC" "min_freq"
    lock_val_in_path "806000" "$BUS_DIR/LLCC" "boost_freq"
    lock_val_in_path "1" "$BUS_DIR/DDRQOS" "min_freq"

    NUM_PWRLVL="$(cat /sys/class/kgsl/kgsl-3d0/num_pwrlevels)"
    MIN_PWRLVL="$(expr $NUM_PWRLVL - 1)"
    lock_val "2147483647" /sys/class/devfreq/*kgsl-3d0/max_freq
    lock_val "0" /sys/class/devfreq/*kgsl-3d0/min_freq
    lock_val "$MIN_PWRLVL" /sys/class/kgsl/kgsl-3d0/default_pwrlevel
    lock_val "$MIN_PWRLVL" /sys/class/kgsl/kgsl-3d0/min_pwrlevel
    lock_val "0" /sys/class/kgsl/kgsl-3d0/max_pwrlevel
    lock_val "0" /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel
    lock_val "0" /sys/class/kgsl/kgsl-3d0/throttling
    lock_val "95" "/sys/class/kgsl/kgsl-3d0/devfreq/mod_percent"

    mask_val "0" "/proc/sys/walt/input_boost/*"
    mask_val "0 0 0 0 0 0 0 0" /proc/sys/walt/input_boost/input_boost_freq
    lock_val "0" "/sys/devices/system/cpu/cpufreq/boost"
    lock_perfhal "0" "9999999"
    mask_val "0" "/proc/sys/walt/sched_boost"
    mask_val "0" "/proc/sys/walt/sched_boost"
}

init_platform_config() {
    set_corectl 0

    rmdir /dev/cpuset/foreground/boost /dev/cpuset/background/untrusted
    lock_val "0-6" /dev/cpuset/system-background/cpus
    lock_val "0-7" /dev/cpuset/foreground/cpus
    echo "$(pidof lspd)" >/dev/cpuset/background/cgroup.procs
    echo "$(pidof logd)" >/dev/cpuset/background/cgroup.procs
    echo "$(pidof traced_probes)" >/dev/cpuset/background/cgroup.procs

    mount -t debugfs none /sys/kernel/debug
    echo "5000000" >/sys/kernel/debug/sched/migration_cost_ns
    echo "12500000" >/sys/kernel/debug/sched/wakeup_granularity_ns

    # mask_val "65536 1048576 16777216" /proc/sys/net/ipv4/tcp_rmem
    # mask_val "65536 524288 16777216" /proc/sys/net/ipv4/tcp_wmem
    mask_val "1000" /proc/sys/net/ipv4/tcp_max_reordering

    if [ "$(getprop ro.hardware)" == "qcom" ]; then
        init_node_qcom
    else
        init_node_mtk
    fi
}

init_oplus_config() {
    mask_val "0" /sys/module/cpufreq_bouncing/parameters/enable
    mask_val "0" /sys/module/cpufreq_effiency/parameters/affect_mode
    mask_val "0" /proc/task_info/task_sched_info/task_sched_info_enable
    mask_val "0" /proc/task_overload/skip_goplus_enabled
    mask_val "0" /proc/oplus_scheduler/sched_assist/sched_assist_enabled
    mask_val "N" /sys/module/oplus_bsp_task_sched/parameters/sched_info_ctrl
    mask_val "0" /sys/devices/platform/soc/soc:oplus-omrg/oplus-omrg0/ruler_enable

    stop vendor.oplus.ormsHalService-aidl-defaults
    stop horae

    setprop persist.sys.horae.enable 1
    for i in $(seq 0 2); do
        mask_val "$i 2147483646" /proc/shell-temp
    done

    pm uninstall --user 0 com.oplus.stdmpp.pixelateservice
    killall -9 com.oplus.stdmpp.pixelateservice
}

gen_teg_config_sql() {
    {
        echo "insert or replace into rules"
        echo -n "(rule_id, rule_version, rule_module, rule_content) values "
        echo -n "(2147483646, 2147483646, '$1', CAST(readfile('$3') AS TEXT));"
        echo "select changes();"
    } >>$MODDIR/config/joyose.sql
}

gen_joyose_sql() {
    {
        echo "UPDATE cloud_config SET version = $2, params = CAST(readfile('$3') AS TEXT)"
        echo -n " WHERE config_name = '$1';"
        echo "SELECT changes();"
    } >>$MODDIR/config/joyose.sql
}

init_joyose_config() {
    JOY_CFG="/data/data/com.xiaomi.joyose/databases/SmartP.db"
    TEG_CFG="/data/data/com.xiaomi.joyose/databases/teg_config.db"
    if [ -f $JOY_CFG ]; then
        am force-stop com.xiaomi.joyose
        $MODDIR/bin/sqlite3 $TEG_CFG "DELETE FROM rules;"
        $MODDIR/bin/sqlite3 $JOY_CFG "DELETE FROM cloud_config;"
        COMMON_JSON="$MODDIR/config/common_config.json"
        COMMON_VERSION="2024010101"
        BOOSTER_VERSION="2029010201"
        if [ "$(getprop ro.hardware)" == "qcom" ]; then
            BOOSTER_JSON="$MODDIR/config/booster_config_qti.json"
        else
            BOOSTER_JSON="$MODDIR/config/booster_config_mtk.json"
        fi
        gen_teg_config_sql "common_config" "$COMMON_VERSION" "$COMMON_JSON"
        gen_teg_config_sql "booster_config" "$BOOSTER_VERSION" "$BOOSTER_JSON"
        $MODDIR/bin/sqlite3 $TEG_CFG ".read $MODDIR/config/joyose.sql"
        rm -rf "$MODDIR/config/joyose.sql"
        pm disable com.xiaomi.joyose/com.xiaomi.joyose.cloud.CloudServerReceiver
        am broadcast com.xiaomi.joyose/com.xiaomi.joyose.JoyoseBroadCastReceiver
    fi

    if [ -f /system_ext/lib64/libmigui.so ]; then
        if [ -n "$(which magisk)" ]; then
            magiskpolicy --live "allow mcd * * *"
            magiskpolicy --live "allow * proc_perfmgr dir { search }"
            magiskpolicy --live "allow * proc_perfmgr file { ioctl read getattr open }"
            magiskpolicy --live "allowxperm * proc_perfmgr file ioctl { 0x6701-0x670F }"
        else
            /data/adb/ksud sepolicy patch "allow mcd * * *"
            /data/adb/ksud sepolicy patch "allow * proc_perfmgr dir { search }"
            /data/adb/ksud sepolicy patch "allow * proc_perfmgr file { ioctl read getattr open }"
            /data/adb/ksud sepolicy patch "allowxperm * proc_perfmgr file ioctl { 0x6701-0x670F }"
        fi
    fi

    stop power-hal-1-0 && start power-hal-1-0
}

init_xiaomi_config() {
    stop minetd
    stop miwild
    stop vendor.xiaomi.hidl.minet
    stop vendor.xiaomi.hidl.miwill
    stop mimd-service
    stop miuibooster

    mask_val "1" /sys/module/migt/parameters/glk_disable
    mask_val "0" /sys/module/migt/parameters/sysctl_boost_stask_to_big
    mask_val "0" /sys/module/migt/parameters/force_stask_to_big
    mask_val "0" /sys/module/migt/parameters/enable_pkg_monitor
    mask_val "0" /sys/module/migt/parameters/glk_freq_limit_walt
    mask_val "1" /sys/module/metis/parameters/thermal_break_enable
    mask_val "0,0,0" /sys/module/metis/parameters/user_min_freq
    mask_val "0,0,0" /sys/module/metis/parameters/min_cluster_freqs
    mask_val "0" /sys/module/metis/parameters/mi_fboost_enable
    mask_val "0" /sys/module/metis/parameters/mi_switch_enable
    mask_val "0" /sys/module/metis/parameters/cluaff_control
    mask_val "0" /sys/module/metis/parameters/limit_bgtask_sched
    mask_val "0" /sys/module/metis/parameters/mi_freq_enable
    mask_val "0" /sys/module/metis/parameters/bug_detect
    mask_val "0" /sys/module/metis/parameters/suspend_vip_enable
    mask_val "0" /sys/module/metis/parameters/mi_link_enable
    mask_val "0" /sys/module/metis/parameters/sched_doctor_enable
    mask_val "0" /sys/module/metis/parameters/vip_link_enable
    mask_val "1" /sys/module/metis/parameters/is_link_enable

    wait_until_login

    am force-stop com.xiaomi.trustservice
    pm uninstall --user 0 com.xiaomi.trustservice

    settings put system miui_app_cache_optimization 0

    init_joyose_config
}

init_brand_specific_config() {
    BRAND="$(getprop ro.product.brand)"
    if [ $BRAND == "OnePlus" ]; then
        init_oplus_config
    elif [ $BRAND == "Xiaomi" ] || [ $BRAND == "Redmi" ]; then
        init_xiaomi_config
    fi
}

init_zram() {
    if ! grep -q zram /proc/swaps; then
        lock_val "1" /sys/class/block/zram0/reset
        lock_val "0" /sys/class/block/zram0/mem_limit
        lock_val "zstd" /sys/class/block/zram0/comp_algorithm
        lock_val "$(cat /proc/meminfo | awk 'NR==1{print $2*1536}')" /sys/class/block/zram0/disksize
        mkswap /dev/block/zram0
        swapon /dev/block/zram0
        rm /dev/block/zram0
        touch /dev/block/zram0 /dev/block/zram1
    fi
}

init_mem() {
    stop lmkd && start lmkd

    wait_until_login

    sleep 30s
    sh $MODDIR/force_compact.sh 2

    mask_val "160" /proc/sys/vm/swappiness
    mask_val "8192" /proc/sys/vm/min_free_kbytes
    mask_val "262144" /proc/sys/vm/extra_free_kbytes
    mask_val "100" /proc/sys/vm/watermark_scale_factor
    mask_val "0" /proc/sys/vm/watermark_boost_factor
    mask_val "1" /proc/sys/vm/overcommit_memory

    stop mimd-service
    lock_val "Y" /sys/kernel/mm/lru_gen/enabled
}

init_android_config() {
    device_config set_sync_disabled_for_tests until_reboot
    device_config put activity_manager max_cached_processes 65535
    device_config put activity_manager max_phantom_processes 65535
    device_config put netd_native happy_eyeballs_enable true
    device_config put netd_native parallel_lookup true
    device_config put netd_native sort_nameservers true
    device_config put runtime_native_boot disable_lock_profiling true
    device_config put lmkd_native use_minfree_levels false
    device_config delete lmkd_native thrashing_limit_critical

    settings put global settings_enable_monitor_phantom_procs false
}

if [ -n "$(which magisk)" ]; then
    magiskpolicy --live "allow system_server * * *"
    magisk --sqlite "insert or replace into settings values ('mnt_ns', 0)"
else
    /data/adb/ksud sepolicy patch "allow system_server * * *"
fi

init_zram
init_platform_config
wait_until_boot_complete
init_android_config
init_brand_specific_config
init_mem
