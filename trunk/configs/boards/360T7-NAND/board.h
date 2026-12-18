/* 360 T7 (MT7981B + MT7976CN) */

#define BOARD_PID               "360T7-NAND"
#define BOARD_NAME              "360T7-NAND"
#define BOARD_DESC              "360 T7 MT7981B router (108M NAND layout)"
#define BOARD_VENDOR_NAME       "360"
#define BOARD_VENDOR_URL        "http://www.360.cn/"
#define BOARD_MODEL_URL         "http://www.360.cn/"
#define BOARD_BOOT_TIME         30
#define BOARD_FLASH_TIME        120

#define BOARD_HAS_5G_11AC               1
#define BOARD_HAS_5G_11AX               1
#define BOARD_HAS_2G_11AX               1
#define BOARD_NUM_ANT_5G_TX             2
#define BOARD_NUM_ANT_5G_RX             2
#define BOARD_NUM_ANT_2G_TX             2
#define BOARD_NUM_ANT_2G_RX             2
#define BOARD_HAS_EPHY_L1000    1
#define BOARD_HAS_EPHY_W1000    1
#define BOARD_NUM_ETH_LEDS              0
#define BOARD_NUM_UPHY_USB3             0
#define BOARD_USB_PORT_SWAP             0

#define USE_IPV6 1

/*
 * The board DTS declares only two gpio-leds:
 *   led-0 { label = "360t7:green";  gpios = <&pio 7 GPIO_ACTIVE_LOW>; };
 *   led-1 { label = "360t7:red";    gpios = <&pio 3 GPIO_ACTIVE_LOW>; };
 * Without these defines rc cannot match any sysfs LED entry,
 * search_gpio_led() returns 0 and every LED_CONTROL() call becomes a
 * no-op, so all front panel LEDs stay dark.
 *
 * Mapping (only two LEDs available):
 *   green -> power / system running
 *   red   -> WAN link up
 */
#define BOARD_LED_POWER         "360t7:green"
#define BOARD_LED_WAN           "360t7:red"