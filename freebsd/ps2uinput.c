#include <dev/evdev/input-event-codes.h>
#include <dev/evdev/input.h>
#include <dev/evdev/uinput.h>
#include <errno.h>
#include <fcntl.h>
#include <libusb20.h>
#include <libusb20_desc.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#define PS2_VID 0x0810
#define PS2_PID 0x0001
#define REPORT_LEN 8
#define NPORTS 2

static const int button_codes[12] = {
	BTN_Y, BTN_B, BTN_A, BTN_X,
	BTN_TL2, BTN_TR2, BTN_TL, BTN_TR,
	BTN_SELECT, BTN_START, BTN_THUMBL, BTN_THUMBR
};

static const int axis_codes[4] = { ABS_X, ABS_Y, ABS_Z, ABS_RZ };

static const int axis_rest[NPORTS][4] = {
	{ 0x80, 0x5f, 0x80, 0x80 },
	{ 0x7f, 0x7f, 0x7f, 0x7f }
};

struct pad {
	int fd;
	uint16_t buttons;
	int axes[4];
	int hat_x;
	int hat_y;
};

struct usb_ctx {
	struct libusb20_backend *be;
	struct libusb20_device *dev;
	struct libusb20_transfer *tr;
	int ep;
};

static volatile sig_atomic_t stop_requested;

static void
on_signal(int sig)
{
	(void)sig;
	stop_requested = 1;
}

static int
clamp255(int v)
{
	if (v < 0)
		return (0);
	if (v > 255)
		return (255);
	return (v);
}

static int
normalize_axis(uint8_t raw, int rest)
{
	int d = (int)raw - rest;

	if (d > -8 && d < 8)
		return (128);
	if (d > 0)
		return (clamp255(128 + d * 127 / (255 - rest > 0 ? 255 - rest : 1)));
	return (clamp255(128 + d * 128 / (rest > 0 ? rest : 1)));
}

static int
emit(int fd, uint16_t type, uint16_t code, int32_t value)
{
	struct input_event ev;

	memset(&ev, 0, sizeof(ev));
	ev.type = type;
	ev.code = code;
	ev.value = value;
	return (write(fd, &ev, sizeof(ev)) == (ssize_t)sizeof(ev) ? 0 : -1);
}

static int
create_uinput(int port)
{
	struct uinput_setup setup;
	struct uinput_abs_setup abs;
	int fd, i;

	fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
	if (fd < 0) {
		perror("open /dev/uinput");
		return (-1);
	}

	if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 ||
	    ioctl(fd, UI_SET_EVBIT, EV_ABS) < 0) {
		perror("UI_SET_EVBIT");
		close(fd);
		return (-1);
	}

	for (i = 0; i < 12; i++) {
		if (ioctl(fd, UI_SET_KEYBIT, button_codes[i]) < 0) {
			perror("UI_SET_KEYBIT");
			close(fd);
			return (-1);
		}
	}

	for (i = 0; i < 4; i++) {
		if (ioctl(fd, UI_SET_ABSBIT, axis_codes[i]) < 0) {
			perror("UI_SET_ABSBIT");
			close(fd);
			return (-1);
		}
		memset(&abs, 0, sizeof(abs));
		abs.code = axis_codes[i];
		abs.absinfo.value = 128;
		abs.absinfo.minimum = 0;
		abs.absinfo.maximum = 255;
		abs.absinfo.fuzz = 2;
		abs.absinfo.flat = 8;
		if (ioctl(fd, UI_ABS_SETUP, &abs) < 0) {
			perror("UI_ABS_SETUP");
			close(fd);
			return (-1);
		}
	}

	if (ioctl(fd, UI_SET_ABSBIT, ABS_HAT0X) < 0 ||
	    ioctl(fd, UI_SET_ABSBIT, ABS_HAT0Y) < 0) {
		perror("UI_SET_ABSBIT hat");
		close(fd);
		return (-1);
	}
	memset(&abs, 0, sizeof(abs));
	abs.code = ABS_HAT0X;
	abs.absinfo.minimum = -1;
	abs.absinfo.maximum = 1;
	if (ioctl(fd, UI_ABS_SETUP, &abs) < 0) {
		perror("UI_ABS_SETUP hat0x");
		close(fd);
		return (-1);
	}
	memset(&abs, 0, sizeof(abs));
	abs.code = ABS_HAT0Y;
	abs.absinfo.minimum = -1;
	abs.absinfo.maximum = 1;
	if (ioctl(fd, UI_ABS_SETUP, &abs) < 0) {
		perror("UI_ABS_SETUP hat0y");
		close(fd);
		return (-1);
	}

	memset(&setup, 0, sizeof(setup));
	setup.id.bustype = BUS_USB;
	setup.id.vendor = 0x045e;
	setup.id.product = 0x0b0c;
	setup.id.version = 0x0106;
	snprintf(setup.name, sizeof(setup.name),
	    "PSX/PS2 Adapter 0810:0001 Port %d", port);
	if (ioctl(fd, UI_DEV_SETUP, &setup) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) {
		perror("uinput create");
		close(fd);
		return (-1);
	}
	return (fd);
}

static void
destroy_uinput(int fd)
{
	if (fd >= 0) {
		ioctl(fd, UI_DEV_DESTROY);
		close(fd);
	}
}

static void
update_pad(struct pad *p, const uint8_t *report, int port)
{
	uint16_t buttons;
	int raw[4], axes[4], hat, hat_x, hat_y, i;

	buttons = (uint16_t)(report[5] >> 4) | ((uint16_t)report[6] << 4);
	raw[0] = report[3];
	raw[1] = report[4];
	raw[2] = report[1];
	raw[3] = report[2];
	for (i = 0; i < 4; i++)
		axes[i] = normalize_axis((uint8_t)raw[i], axis_rest[port][i]);

	hat = report[5] & 0x0f;
	hat_x = 0;
	hat_y = 0;
	if (hat < 8) {
		if (hat >= 5 && hat <= 7)
			hat_x = -1;
		else if (hat >= 1 && hat <= 3)
			hat_x = 1;
		if (hat == 0 || hat == 1 || hat == 7)
			hat_y = 1;
		else if (hat >= 3 && hat <= 5)
			hat_y = -1;
	}

	if (p->fd < 0)
		return;

	for (i = 0; i < 12; i++) {
		if ((buttons ^ p->buttons) & (1U << i))
			emit(p->fd, EV_KEY, button_codes[i],
			    (buttons & (1U << i)) ? 1 : 0);
	}
	for (i = 0; i < 4; i++) {
		if (axes[i] != p->axes[i])
			emit(p->fd, EV_ABS, axis_codes[i], axes[i]);
	}
	if (hat_x != p->hat_x)
		emit(p->fd, EV_ABS, ABS_HAT0X, hat_x);
	if (hat_y != p->hat_y)
		emit(p->fd, EV_ABS, ABS_HAT0Y, hat_y);
	emit(p->fd, EV_SYN, SYN_REPORT, 0);

	p->buttons = buttons;
	p->hat_x = hat_x;
	p->hat_y = hat_y;
	for (i = 0; i < 4; i++)
		p->axes[i] = axes[i];
}

static void
usb_close(struct usb_ctx *ctx)
{
	if (ctx->dev != NULL) {
		libusb20_dev_close(ctx->dev);
		libusb20_dev_free(ctx->dev);
		ctx->dev = NULL;
	}
	if (ctx->be != NULL) {
		libusb20_be_free(ctx->be);
		ctx->be = NULL;
	}
	ctx->tr = NULL;
}

static int
usb_open(struct usb_ctx *ctx)
{
	struct libusb20_device *dev, *found = NULL;
	struct LIBUSB20_DEVICE_DESC_DECODED *desc;
	struct libusb20_config *config;
	int i, j, ep = 0;

	memset(ctx, 0, sizeof(*ctx));
	ctx->be = libusb20_be_alloc_default();
	if (ctx->be == NULL)
		return (-1);

	dev = NULL;
	while ((dev = libusb20_be_device_foreach(ctx->be, dev)) != NULL) {
		desc = libusb20_dev_get_device_desc(dev);
		if (desc != NULL && desc->idVendor == PS2_VID &&
		    desc->idProduct == PS2_PID) {
			found = dev;
			break;
		}
	}
	if (found == NULL)
		goto fail;

	config = libusb20_dev_alloc_config(found,
	    libusb20_dev_get_config_index(found));
	if (config != NULL) {
		for (i = 0; i < config->num_interface && ep == 0; i++) {
			for (j = 0; j < config->interface[i].num_endpoints; j++) {
				struct libusb20_endpoint *endp;

				endp = &config->interface[i].endpoints[j];
				if ((endp->desc.bEndpointAddress & 0x80) != 0 &&
				    (endp->desc.bmAttributes & 0x03) == 1) {
					ep = endp->desc.bEndpointAddress & 0x0f;
					break;
				}
			}
		}
		free(config);
	}
	if (ep == 0)
		goto fail;

	if (libusb20_dev_kernel_driver_active(found, 0) > 0)
		libusb20_dev_detach_kernel_driver(found, 0);
	if (libusb20_dev_open(found, 1) != 0)
		goto fail;

	ctx->tr = libusb20_tr_get_pointer(found, 0);
	if (ctx->tr == NULL || libusb20_tr_open(ctx->tr, REPORT_LEN, 1, ep) != 0)
		goto fail;

	ctx->dev = found;
	ctx->ep = ep;
	return (0);

fail:
	usb_close(ctx);
	return (-1);
}

static void
usage(const char *prog)
{
	fprintf(stderr, "usage: %s [-d] [-p pidfile]\n", prog);
}

int
main(int argc, char **argv)
{
	struct pad pads[NPORTS];
	struct usb_ctx ctx;
	const char *pidfile = NULL;
	uint8_t report[REPORT_LEN];
	uint32_t actlen;
	int foreground = 1, i, port;
	int ch, status;

	while ((ch = getopt(argc, argv, "dp:h")) != -1) {
		switch (ch) {
		case 'd':
			foreground = 0;
			break;
		case 'p':
			pidfile = optarg;
			break;
		case 'h':
		default:
			usage(argv[0]);
			return (ch == 'h' ? 0 : 1);
		}
	}

	if (pidfile != NULL) {
		FILE *fp = fopen(pidfile, "r");

		if (fp != NULL) {
			long oldpid;

			if (fscanf(fp, "%ld", &oldpid) == 1 && oldpid > 0 &&
			    kill((pid_t)oldpid, 0) == 0) {
				fclose(fp);
				return (0);
			}
			fclose(fp);
		}
	}

	if (!foreground) {
		pid_t pid = fork();

		if (pid < 0) {
			perror("fork");
			return (1);
		}
		if (pid > 0)
			return (0);
		setsid();
		close(0);
		close(1);
		close(2);
		open("/dev/null", O_RDONLY);
		open("/dev/null", O_WRONLY);
		open("/dev/null", O_WRONLY);
		if (pidfile != NULL) {
			FILE *fp = fopen(pidfile, "w");

			if (fp != NULL) {
				fprintf(fp, "%d\n", (int)getpid());
				fclose(fp);
			}
		}
	}

	signal(SIGINT, on_signal);
	signal(SIGTERM, on_signal);
	signal(SIGHUP, on_signal);

	memset(pads, 0, sizeof(pads));
	for (i = 0; i < NPORTS; i++)
		pads[i].fd = -1;

	while (!stop_requested) {
		if (usb_open(&ctx) != 0) {
			sleep(1);
			continue;
		}
		for (i = 0; i < NPORTS; i++) {
			pads[i].fd = create_uinput(i + 1);
			memset(&pads[i].buttons, 0, sizeof(pads[i].buttons));
			memset(pads[i].axes, 0, sizeof(pads[i].axes));
			pads[i].hat_x = 0;
			pads[i].hat_y = 0;
		}
		if (pads[0].fd < 0 || pads[1].fd < 0) {
			sleep(2);
		} else {
			while (!stop_requested) {
				actlen = 0;
				status = libusb20_tr_bulk_intr_sync(ctx.tr,
				    report, REPORT_LEN, &actlen, 1000);
				if (status != 0) {
					if (status == LIBUSB20_TRANSFER_TIMED_OUT)
						continue;
					break;
				}
				if (actlen >= REPORT_LEN &&
				    (report[0] == 1 || report[0] == 2)) {
					port = report[0] - 1;
					update_pad(&pads[port], report, port);
				}
			}
		}
		for (i = 0; i < NPORTS; i++) {
			destroy_uinput(pads[i].fd);
			pads[i].fd = -1;
		}
		usb_close(&ctx);
	}

	if (pidfile != NULL)
		unlink(pidfile);
	return (0);
}
