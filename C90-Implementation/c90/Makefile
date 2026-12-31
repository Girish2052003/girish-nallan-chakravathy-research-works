CC ?= cc
AR ?= ar
CFLAGS ?= -O3
STRICT = -std=c90 -pedantic-errors -Wall -Wextra -Werror
BUILD = $(CC) $(CPPFLAGS) $(CFLAGS) $(STRICT)
SRC = chord.c action.c point.c field.c shake.c
OBJ = $(SRC:.c=.o)
HEADERS = chord.h internal.h shake.h
FIXTURES = tests/kat.c tests/vectors.h
TINY = -DCH_TEST_TINY
.PHONY: all check full clean fixtures affine actions sanitize single-check

all: libchord.a libchord-checked.a libchord-tape.a chord_demo

%.o: %.c $(HEADERS)
	$(BUILD) -c $< -o $@

libchord.a: $(OBJ)
	$(AR) rcs $@ $^

checked/checked.o: checked/checked.h

tape/tape.o: tape/tape.h checked/checked.h

libchord-tape.a: $(OBJ) checked/checked.o tape/tape.o
	$(AR) rcs $@ $^

libchord-checked.a: $(OBJ) checked/checked.o
	$(AR) rcs $@ $^

chord_demo: demo.c libchord.a
	$(BUILD) demo.c libchord.a -o $@

kat: $(SRC) $(HEADERS) $(FIXTURES)
	$(BUILD) $(TINY) $(SRC) tests/kat.c -o $@

kat-small: $(SRC) $(HEADERS) $(FIXTURES)
	$(BUILD) $(TINY) -DCH_SMALL $(SRC) tests/kat.c -o $@

single-check: single/chord_bounded.c single/chord_checked.c single/chord_tape.c
	sh amalgamate.sh | cmp - $<
	$(BUILD) -DCH_DEMO $< -o demo-single
	$(BUILD) $(TINY) $< tests/kat.c -o kat-single
	./kat-single light
	sh checked/amalgamate.sh | cmp - single/chord_checked.c
	$(BUILD) $(TINY) single/chord_checked.c checked/test.c -o kat-checked-single
	./kat-checked-single light
	sh tape/amalgamate.sh | cmp - single/chord_tape.c
	$(BUILD) $(TINY) single/chord_tape.c tape/test.c -o kat-tape-single
	./kat-tape-single light

check: all kat kat-small single-check
	./kat light
	./kat-small light

full: kat
	./kat full

fixtures:
	python3 -IBS tests/vectors.py | cmp - tests/vectors.h
	python3 -IBS tests/table.py | cmp - tests/velu.h

affine:
	$(BUILD) $(TINY) tests/check_affine.c field.c point.c shake.c -o check-affine
	./check-affine
	$(BUILD) $(TINY) -DCH_SMALL tests/check_affine.c field.c point.c shake.c -o check-affine-small
	./check-affine-small

actions:
	$(BUILD) $(TINY) tests/check_actions.c action.c field.c point.c shake.c -o check-actions
	./check-actions
	$(BUILD) $(TINY) -DCH_SMALL tests/check_actions.c action.c field.c point.c shake.c -o check-actions-small
	./check-actions-small

sanitize:
	$(CC) $(STRICT) $(TINY) -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer $(SRC) tests/kat.c -o kat-sanitize
	./kat-sanitize light
	$(CC) $(STRICT) $(TINY) -DCH_SMALL -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer $(SRC) tests/kat.c -o kat-sanitize-small
	./kat-sanitize-small light

clean:
	$(RM) $(OBJ) checked/checked.o tape/tape.o libchord-tape.a kat-tape-single libchord.a libchord-checked.a kat-checked-single chord_demo demo-single kat kat-small kat-single kat-sanitize kat-sanitize-small
	$(RM) check-affine check-affine-small check-actions check-actions-small check-tiny check-tiny-small

.PHONY: tiny-field
tiny-field:
	$(BUILD) $(TINY) tests/check_tiny_field.c field.c -o check-tiny
	./check-tiny
	$(BUILD) $(TINY) -DCH_SMALL tests/check_tiny_field.c field.c -o check-tiny-small
	./check-tiny-small
