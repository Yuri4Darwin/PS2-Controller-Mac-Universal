CC ?= cc
CFLAGS += -Wall -Wextra

all: ps2uinput

ps2uinput: ps2uinput.c
	$(CC) $(CFLAGS) -o $@ $< -lusb

clean:
	rm -f ps2uinput

.PHONY: all clean
