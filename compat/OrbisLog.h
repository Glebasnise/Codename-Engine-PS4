// Replaces FunkinNative's log header: warnings from the borrowed files go to stdout.
#pragma once
#include <stdio.h>
#define ORBIS_LOG_LINE(...) (printf(__VA_ARGS__), printf("\n"))
#define ORBIS_INFO(...) ORBIS_LOG_LINE(__VA_ARGS__)
#define ORBIS_WARN(...) ORBIS_LOG_LINE(__VA_ARGS__)
#define ORBIS_ERROR(...) ORBIS_LOG_LINE(__VA_ARGS__)
