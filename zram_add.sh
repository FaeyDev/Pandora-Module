#!/system/bin/sh

ZRAM_NO="$(cat /sys/class/zram-control/hot_add)"
ZRAM_SIZE="$(cat /proc/meminfo | awk 'NR==1{print $2*1536}')"

[ -z "$ZRAM_NO" ] && echo "Can't add zram device!" && exit 1

echo 1 >"/sys/class/block/zram$ZRAM_NO/reset"
echo 0 >"/sys/class/block/zram$ZRAM_NO/mem_limit"
echo "zstd" >"/sys/class/block/zram$ZRAM_NO/comp_algorithm"
echo "$ZRAM_SIZE" >"/sys/class/block/zram$ZRAM_NO/disksize"
mkswap /dev/block/zram$ZRAM_NO
swapon /dev/block/zram$ZRAM_NO
