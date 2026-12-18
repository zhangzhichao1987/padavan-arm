#include <string.h>
#include <dirent.h>

/* board.h (installed as ralink_board.h) supplies BOARD_LED_POWER / BOARD_LED_WAN */
#include <ralink_board.h>

#include "gpioutils.h"

/*
 * LED device names are board specific: they follow the "label" property of
 * the gpio-leds node in the board DTS. Boards whose DTS uses a different
 * naming scheme (e.g. "angel:green" / "angel:red" on MT7981 targets) must
 * declare the real names in board.h:
 *
 *   #define BOARD_LED_POWER      "angel:green"
 *   #define BOARD_LED_WAN        "angel:green"
 *
 * The defaults below preserve the historic MIPS-target names.
 */
#ifndef BOARD_LED_POWER
#define BOARD_LED_POWER		"blue:status"
#endif
#ifndef BOARD_LED_WAN
#define BOARD_LED_WAN		"green:status"
#endif

/* legacy aliases still accepted when scanning sysfs */
#define LED_NAME_POWER_ALT	"power"
#define LED_NAME_WAN_ALT	"wan"

const char* led_to_name(int led)
{
	switch (led)
	{
		case LED_PWR:
			return BOARD_LED_POWER;
		case LED_WIFI:
			return "wifi";
		case LED_SW2G:
			return "sw2g";
		case LED_SW5G:
			return "sw5g";
		case LED_WAN:
			return BOARD_LED_WAN;
		case LED_LAN:
			return "lan";
		case LED_USB:
			return "usb";
		case LED_USB2:
			return "usb2";
		case LED_ROUTER:
			return "router";
		default:
			break;
	}
	return NULL;
}

int
search_gpio_led(void)
{
	static int leds = -1;
	const char* leds_dir = "/sys/devices/platform/gpio-leds/leds";
	DIR *dp;
	struct dirent *dirp;

	if (leds < 0)
	{
		leds = 0;
		if ((dp = opendir(leds_dir)) == NULL)
			return leds;

		while ((dirp = readdir(dp)) != NULL)
		{
			if (dirp->d_type == DT_DIR) {
				if (!strcmp(dirp->d_name, LED_NAME_POWER_ALT) ||
				    !strcmp(dirp->d_name, BOARD_LED_POWER)) {
					leds |= LED_PWR;
				} else if (!strcmp(dirp->d_name, "wifi")) {
					leds |= LED_WIFI;
				} else if (!strcmp(dirp->d_name, "sw2g")) {
					leds |= LED_SW2G;
				} else if (!strcmp(dirp->d_name, "sw5g")) {
					leds |= LED_SW5G;
				} else if (!strcmp(dirp->d_name, LED_NAME_WAN_ALT) ||
				           !strcmp(dirp->d_name, BOARD_LED_WAN)) {
					leds |= LED_WAN;
				} else if (!strcmp(dirp->d_name, "lan")) {
					leds |= LED_LAN;
				} else if (!strcmp(dirp->d_name, "usb")) {
					leds |= LED_USB;
				} else if (!strcmp(dirp->d_name, "usb2")) {
					leds |= LED_USB2;
				} else if (!strcmp(dirp->d_name, "router")) {
					leds |= LED_ROUTER;
				}
			}
		}

		closedir(dp);
	}

	return leds;
}

int
search_gpio_btn(void)
{
	static int btns = -1;
	/*
	 * Node name follows the DTS compatible: "gpio-keys-polled" for polled
	 * keys, plain "gpio-keys" for interrupt driven keys. Try both so that
	 * boards using either binding get their buttons recognised.
	 */
	const char* dts_dirs[] = {
		"/sys/firmware/devicetree/base/gpio-keys-polled",
		"/sys/firmware/devicetree/base/gpio-keys"
	};
	DIR *dp;
	struct dirent *dirp;
	int i;

	if (btns < 0)
	{
		btns = 0;
		for (i = 0; i < (int)(sizeof(dts_dirs)/sizeof(dts_dirs[0])); i++) {
			if ((dp = opendir(dts_dirs[i])) == NULL)
				continue;

			while ((dirp = readdir(dp)) != NULL)
			{
				if (dirp->d_type == DT_DIR) {
					if (!strcmp(dirp->d_name, "reset") ||
					    !strcmp(dirp->d_name, "button-reset")) {
						btns |= BTN_RESET;
					} else if (!strcmp(dirp->d_name, "wps") ||
					           !strcmp(dirp->d_name, "button-wps")) {
						btns |= BTN_WPS;
					} else if (!strcmp(dirp->d_name, "fn1") ||
					           !strcmp(dirp->d_name, "button-fn1")) {
						btns |= BTN_FN1;
					} else if (!strcmp(dirp->d_name, "fn2") ||
					           !strcmp(dirp->d_name, "button-fn2")) {
						btns |= BTN_FN2;
					}
				}
			}

			closedir(dp);

			if (btns)
				break;
		}
	}

	return btns;
}