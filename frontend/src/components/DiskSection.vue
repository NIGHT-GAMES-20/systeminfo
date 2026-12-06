<template>
  <div class="bg-mist-700/30 w-full min-w-0 h-auto py-5 px-6 flex flex-col gap-5 backdrop-blur-sm text-white rounded-xl">
    <!-- Header: title, totals, SMART timestamp -->
    <div class="flex flex-row flex-wrap items-start justify-between gap-3">
      <div class="flex flex-col gap-1">
        <span class="text-xl font-semibold text-amber-50">Storage</span>
        <span v-if="storage" class="text-sm text-mist-400 tabular-nums">
          <span class="text-white">{{ storage.total_used_gb }} GB</span>
          of {{ storage.total_capacity_gb }} GB used ·
          {{ storage.total_available_gb }} GB free
        </span>
      </div>
      <span
        v-if="storage?.smart_last_updated"
        class="flex items-center gap-1.5 rounded-full bg-white/5 px-3 py-1 text-xs text-mist-400 tabular-nums"
      >
        <Clock :size="13" />
        SMART updated {{ storage.smart_last_updated }}
      </span>
    </div>

    <!-- Overall usage -->
    <div v-if="storage" class="h-1.5 overflow-hidden rounded-full bg-white/10">
      <div
        class="h-full rounded-full transition-[width] duration-500"
        :class="level(percentOf(storage.total_used_gb, storage.total_capacity_gb)).bar"
        :style="{ width: `${percentOf(storage.total_used_gb, storage.total_capacity_gb)}%` }"
      />
    </div>

    <p v-if="!storage" class="text-sm text-mist-400">Loading storage data…</p>
    <p v-else-if="!storage.mounts?.length" class="text-sm text-mist-400">No mounted drives found.</p>

    <!-- One card per mount -->
    <div v-else class="grid grid-cols-1 gap-4 lg:grid-cols-2 min-[118.75rem]:grid-cols-4">
      <div
        v-for="data in storage.mounts"
        :key="data.mount_point"
        class="flex min-w-0 flex-col gap-3 rounded-xl bg-black/20 p-4"
      >
        <div class="flex items-start justify-between gap-3">
          <div class="flex min-w-0 flex-col gap-0.5">
            <span class="truncate font-mono font-semibold" :title="data.mount_point">{{ data.mount_point }}</span>
            <span class="truncate text-xs text-mist-400" :title="data.device_name">{{ data.device_name }}</span>
          </div>
          <span class="text-2xl font-semibold leading-none tabular-nums" :class="level(data.usage_percent).text">
            {{ data.usage_percent }}<span class="text-sm">%</span>
          </span>
        </div>

        <div
          class="h-2 overflow-hidden rounded-full bg-white/10"
          role="progressbar"
          :aria-label="`${data.mount_point} usage`"
          aria-valuemin="0"
          aria-valuemax="100"
          :aria-valuenow="clamp(data.usage_percent)"
        >
          <div
            class="h-full rounded-full transition-[width] duration-500"
            :class="level(data.usage_percent).bar"
            :style="{ width: `${clamp(data.usage_percent)}%` }"
          />
        </div>

        <div class="flex flex-wrap justify-between gap-x-3 text-xs text-mist-400 tabular-nums">
          <span><span class="text-white">{{ data.used_gb }} GB</span> of {{ data.total_gb }} GB</span>
          <span>{{ data.available_gb }} GB free</span>
        </div>

        <div class="mt-auto flex flex-wrap gap-2 text-xs text-mist-300">
          <span class="rounded-md bg-white/5 px-2 py-1 font-mono">{{ data.file_system }}</span>
          <span v-if="data.is_removable" class="flex items-center gap-1 rounded-md bg-white/5 px-2 py-1">
            <Usb :size="13" />
            Removable
          </span>
        </div>
      </div>
    </div>

    <!-- Live disk I/O, one card per device -->
    <div v-if="storage?.io_stats?.length" class="flex flex-col gap-3">
      <span class="text-sm font-semibold text-amber-50">Disk I/O</span>
      <div class="grid grid-cols-1 gap-4 lg:grid-cols-2 min-[118.75rem]:grid-cols-4">
        <div
          v-for="data in storage.io_stats"
          :key="data.device"
          class="flex min-w-0 flex-col gap-3 rounded-xl bg-black/20 p-4"
        >
          <span class="truncate font-mono font-semibold" :title="data.device">{{ data.device }}</span>

          <div class="grid grid-cols-2 gap-3 tabular-nums">
            <div class="flex min-w-0 flex-col gap-1.5">
              <span class="flex items-center gap-1 text-xs text-mist-400">
                <ArrowDown :size="13" class="text-teal-300" />
                Read
              </span>
              <span class="text-2xl font-semibold leading-none">
                {{ data.read_mb_per_sec.toFixed(2) }}
                <span class="text-xs font-normal text-mist-400">MB/s</span>
              </span>
              <span class="text-xs text-mist-400">{{ data.read_iops.toFixed(1) }} IOPS</span>
            </div>

            <div class="flex min-w-0 flex-col gap-1.5 border-l border-white/10 pl-3">
              <span class="flex items-center gap-1 text-xs text-mist-400">
                <ArrowUp :size="13" class="text-sky-300" />
                Write
              </span>
              <span class="text-2xl font-semibold leading-none">
                {{ data.write_mb_per_sec.toFixed(2) }}
                <span class="text-xs font-normal text-mist-400">MB/s</span>
              </span>
              <span class="text-xs text-mist-400">{{ data.write_iops.toFixed(1) }} IOPS</span>
            </div>
          </div>

          <div class="mt-auto flex flex-wrap justify-between gap-x-3 border-t border-white/10 pt-3 text-xs text-mist-400 tabular-nums">
            <span>Total read <span class="text-white">{{ data.total_read_gb.toFixed(2) }} GB</span></span>
            <span>Total written <span class="text-white">{{ data.total_written_gb.toFixed(2) }} GB</span></span>
          </div>
        </div>
      </div>
    </div>
    <!-- SMART health, one card per physical drive -->
    <div v-if="storage?.smart_drives?.length" class="flex flex-col gap-3">
      <span class="text-sm font-semibold text-amber-50">Drive Health</span>
      <div class="grid grid-cols-1 items-start gap-4 lg:grid-cols-2">
        <SmartDriveCard v-for="data in storage.smart_drives" :key="data.device" :drive="data" />
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { useSystemMetrics } from '../composables/useSystemMetrics';
import { ArrowDown, ArrowUp, Clock, Usb } from '@lucide/vue';
import SmartDriveCard from './SmartDriveCard.vue';

const { storage } = useSystemMetrics();

// Keeps bar widths within 0–100, even for missing or odd values
function clamp(value: number | string): number {
  return Math.min(100, Math.max(0, Number(value) || 0));
}

function percentOf(used: number | string, total: number | string): number {
  return Number(total) > 0 ? clamp((Number(used) / Number(total)) * 100) : 0;
}

// Teal is the normal accent; amber and red only appear when a drive is filling up
function level(percent: number | string) {
  const p = clamp(percent);
  if (p >= 90) return { bar: 'bg-red-400', text: 'text-red-400' };
  if (p >= 75) return { bar: 'bg-amber-400', text: 'text-amber-300' };
  return { bar: 'bg-teal-400', text: 'text-teal-300' };
}
</script>
