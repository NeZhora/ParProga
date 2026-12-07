CC = gcc
CFLAGS ?= -O2 -std=c11 -Wall -Wextra -Wpedantic

numerov: numerov.c ../wall_time.h
	$(CC) $(CFLAGS) -fopenmp $< -o $@ -lm
