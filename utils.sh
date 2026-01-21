mkdir -p /dev/mount_masks

# $1:value $2:path
lock_val() {
    for file in $(find $2); do
        file="$(realpath $file)"
        umount "$file"
        chmod +w "$file"
        echo "$1" >"$file"
        chmod -w "$file"
        restorecon -R -F "$file" > /dev/null 2>&1
    done
}

# $1:value $2:path $3:filename
lock_val_in_path() {
    for file in $(find $2 -name $3); do
        lock_val "$1" "$file"
    done
}

# $1:value $2:path
mask_val() {
    for file in $(find $2); do
        lock_val "$1" "$file"

        TIME="$(date "+%s%N")"
        echo "$1" >"/dev/mount_masks/mount_mask_$TIME"
        mount --bind "/dev/mount_masks/mount_mask_$TIME" "$file"
        restorecon -R -F "$file" > /dev/null 2>&1
    done
}

# $1:value $2:path $3:filename
mask_val_in_path() {
    for file in $(find $2 -name $3); do
        mask_val "$1" "$file"
    done
}

# $1:min $2:max
lock_perfhal() {
    mask_val "0:$1 1:$1 2:$1 3:$1 4:$1 5:$1 6:$1 7:$1" "/sys/kernel/msm_performance/parameters/cpu_min_freq"
    mask_val "0:$2 1:$2 2:$2 3:$2 4:$2 5:$2 6:$2 7:$2" "/sys/kernel/msm_performance/parameters/cpu_max_freq"
}

wait_until_boot_complete() {
    # in case of /data encryption is disabled
    while [ "$(getprop sys.boot_completed)" != "1" ]; do
        sleep 1
    done
}

wait_until_login() {
    # in case of the user unlocked the screen
    until [ -d "/data/data/android" ]; do
        sleep 1
    done
}

set_governor() {
    lock_val "$1" "/sys/devices/system/cpu/cpu*/cpufreq/scaling_governor"
}

set_corectl() {
    mask_val "$1" "/sys/devices/system/cpu/cpu*/core_ctl/enable"
}
