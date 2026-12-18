##################################################################
# Board PID      # Board Name     # PRODUCT # Note
##################################################################
# 360T7-NAND     # 360T7-NAND     # MT7981  # 108M NAND, MT7976CN
##################################################################

CFLAGS += -DBOARD_360T7_NAND -DBOARD_MT7915_DBDC
# MT7981 SoC has a single GMAC (eth0) used as the DSA conduit of the
# onboard MT7531 switch. Switch user ports are exposed as
# lan1/lan2/lan3/wan, so the WAN netdev name is "wan" (no eth1 on this
# board). This switch also selects the matching LED device names that
# are declared in the board DTS.
CFLAGS += -DBOARD_DSA_SWITCH
BOARD_NUM_USB_PORTS=1
CONFIG_BOARD_RAM_SIZE=128

USE_IPV6=1