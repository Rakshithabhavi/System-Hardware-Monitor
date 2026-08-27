/*
 * monitor.c — Windows hardware telemetry engine
 *
 * Reads overall CPU usage and RAM usage every second.
 * Prints one JSON object per line for the Java server to consume.
 *
 * Compile:
 *   gcc monitor.c -o monitor.exe
 *
 * Run:
 *   .\monitor.exe
 *
 * Stop:
 *   Ctrl + C
 */

#include <windows.h>
#include <stdio.h>

typedef struct {
    ULONGLONG idle;
    ULONGLONG kernel;
    ULONGLONG user;
} CpuTimes;

static ULONGLONG filetimeToU64(FILETIME fileTime) {
    return ((ULONGLONG)fileTime.dwHighDateTime << 32) |
           fileTime.dwLowDateTime;
}

static int getCpuTimes(CpuTimes *times) {
    FILETIME idleTime;
    FILETIME kernelTime;
    FILETIME userTime;

    if (!GetSystemTimes(&idleTime, &kernelTime, &userTime)) {
        fprintf(stderr, "GetSystemTimes failed: %lu\n", GetLastError());
        return 0;
    }

    times->idle = filetimeToU64(idleTime);
    times->kernel = filetimeToU64(kernelTime);
    times->user = filetimeToU64(userTime);

    return 1;
}

/*
 * Windows kernel time includes idle time.
 * CPU usage = (total elapsed time - idle elapsed time) / total elapsed time.
 */
static double calculateCpuUsage(CpuTimes previous, CpuTimes current) {
    ULONGLONG idleDifference = current.idle - previous.idle;
    ULONGLONG kernelDifference = current.kernel - previous.kernel;
    ULONGLONG userDifference = current.user - previous.user;

    ULONGLONG totalDifference = kernelDifference + userDifference;

    if (totalDifference == 0) {
        return 0.0;
    }

    double busyTime = (double)(totalDifference - idleDifference);
    double cpuUsage = (busyTime / (double)totalDifference) * 100.0;

    if (cpuUsage < 0.0) {
        return 0.0;
    }

    if (cpuUsage > 100.0) {
        return 100.0;
    }

    return cpuUsage;
}

static int getMemoryUsage(
    unsigned long long *totalMemoryMb,
    unsigned long long *usedMemoryMb,
    double *memoryUsagePercent
) {
    MEMORYSTATUSEX memoryStatus;
    memoryStatus.dwLength = sizeof(MEMORYSTATUSEX);

    if (!GlobalMemoryStatusEx(&memoryStatus)) {
        fprintf(stderr, "GlobalMemoryStatusEx failed: %lu\n", GetLastError());
        return 0;
    }

    *totalMemoryMb =
        memoryStatus.ullTotalPhys / (1024ULL * 1024ULL);

    *usedMemoryMb =
        (memoryStatus.ullTotalPhys - memoryStatus.ullAvailPhys) /
        (1024ULL * 1024ULL);

    *memoryUsagePercent = (double)memoryStatus.dwMemoryLoad;

    return 1;
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);

    CpuTimes previousCpuTimes;

    if (!getCpuTimes(&previousCpuTimes)) {
        fprintf(stderr, "Unable to initialize CPU monitoring.\n");
        return 1;
    }

    while (1) {
        Sleep(1000);

        CpuTimes currentCpuTimes;

        if (!getCpuTimes(&currentCpuTimes)) {
            continue;
        }

        double cpuUsage =
            calculateCpuUsage(previousCpuTimes, currentCpuTimes);

        previousCpuTimes = currentCpuTimes;

        unsigned long long totalMemoryMb;
        unsigned long long usedMemoryMb;
        double memoryUsagePercent;

        if (!getMemoryUsage(
                &totalMemoryMb,
                &usedMemoryMb,
                &memoryUsagePercent
            )) {
            continue;
        }

        printf(
            "{\"cpu_percent\": %.2f, "
            "\"ram_used_mb\": %llu, "
            "\"ram_total_mb\": %llu, "
            "\"ram_percent\": %.2f}\n",
            cpuUsage,
            usedMemoryMb,
            totalMemoryMb,
            memoryUsagePercent
        );
    }

    return 0;
}