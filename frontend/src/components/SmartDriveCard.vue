<template>
  <div class="flex min-w-0 flex-col gap-4 rounded-xl bg-black/20 p-4">
    <!-- Identity and overall health -->
    <div class="flex items-start justify-between gap-3">
      <div class="flex min-w-0 flex-col gap-0.5">
        <span class="truncate font-semibold" :title="drive.model_name">{{ drive.model_name || drive.device }}</span>
        <span class="truncate text-xs text-mist-400">
          <span class="font-mono">{{ drive.device }}</span>
          <template v-if="drive.protocol"> · {{ drive.protocol }}</template>
          <template v-if="drive.capacity_bytes"> · {{ formatCapacity(drive.capacity_bytes) }}</template>
        </span>
      </div>
      <span class="flex shrink-0 items-center gap-1 rounded-full px-2.5 py-1 text-xs font-medium" :class="health.style">
        <component :is="health.icon" v-if="health.icon" :size="14" />
        {{ health.label }}
      </span>
    </div>

    <p v-if="drive.error" class="rounded-lg bg-red-400/10 px-3 py-2 text-xs text-red-300 wrap-anywhere">
      {{ drive.error }}
    </p>

    <!-- Key readings -->
    <div class="grid grid-cols-2 gap-2 sm:grid-cols-4">
      <div v-for="stat in stats" :key="stat.label" class="flex flex-col gap-1.5 rounded-lg bg-white/5 p-3">
        <span class="text-xs text-mist-400">{{ stat.label }}</span>
        <span class="text-xl font-semibold leading-none tabular-nums" :class="stat.color">
          {{ stat.value }}<span v-if="stat.unit && stat.value !== '—'" class="ml-0.5 text-xs font-normal text-mist-400">{{ stat.unit }}</span>
        </span>
      </div>
    </div>

    <!-- Lifetime transfer and identifiers -->
    <div class="flex flex-wrap gap-x-5 gap-y-1 text-xs text-mist-400 tabular-nums">
      <span v-if="hostReads">Host reads <span class="text-white">{{ hostReads }}</span></span>
      <span v-if="hostWrites">Host writes <span class="text-white">{{ hostWrites }}</span></span>
      <span v-if="drive.serial_number">Serial <span class="font-mono text-white">{{ drive.serial_number }}</span></span>
      <span v-if="drive.firmware_version">Firmware <span class="font-mono text-white">{{ drive.firmware_version }}</span></span>
    </div>

    <!-- Raw attributes, collapsed by default -->
    <details v-if="drive.ata_attributes?.length" class="group border-t border-white/10 pt-3">
      <summary class="flex cursor-pointer list-none items-center gap-1.5 text-xs text-mist-400 hover:text-white [&::-webkit-details-marker]:hidden">
        <ChevronRight :size="14" class="transition-transform group-open:rotate-90" />
        SMART attributes ({{ drive.ata_attributes.length }})
        <span v-if="failingCount" class="text-red-400">· {{ failingCount }} at or below threshold</span>
      </summary>

      <div class="mt-3 max-h-72 overflow-auto rounded-lg bg-black/20">
        <table class="w-full text-xs text-white tabular-nums">
          <thead class="sticky top-0 bg-mist-900 text-mist-400">
            <tr class="text-right">
              <th class="px-2 py-2 font-medium">ID</th>
              <th class="px-2 py-2 text-left font-medium">Attribute</th>
              <th class="px-2 py-2 font-medium">Value</th>
              <th class="px-2 py-2 font-medium">Worst</th>
              <th class="px-2 py-2 font-medium">Thresh</th>
              <th class="px-2 py-2 font-medium">Raw</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="attr in drive.ata_attributes"
              :key="attr.id"
              class="border-t border-white/5 text-right"
              :class="isFailing(attr) ? 'bg-red-400/10 text-red-300' : 'hover:bg-white/5'"
            >
              <td class="px-2 py-1.5 text-mist-400">{{ attr.id }}</td>
              <td class="px-2 py-1.5 text-left">{{ attr.name.replaceAll('_', ' ') }}</td>
              <td class="px-2 py-1.5">{{ attr.value }}</td>
              <td class="px-2 py-1.5">{{ attr.worst }}</td>
              <td class="px-2 py-1.5">{{ attr.thresh }}</td>
              <td class="px-2 py-1.5 font-mono whitespace-nowrap">{{ attr.raw_string }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </details>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import { ChevronRight, ShieldAlert, ShieldCheck } from '@lucide/vue';

interface SmartAttribute {
  id: number
  name: string
  value: number
  worst: number
  thresh: number
  raw_value: number
  raw_string: string
}

interface SmartDrive {
  device: string
  protocol?: string | null
  model_name?: string
  serial_number?: string
  firmware_version?: string
  capacity_bytes?: number | null
  smart_passed?: boolean | null
  temperature_celsius?: number | null
  power_on_hours?: number | null
  power_cycle_count?: number | null
  percentage_used?: number | null
  ata_attributes?: SmartAttribute[] | null
  error?: string | null
}

const props = defineProps<{
  drive: SmartDrive
}>()

const health = computed(() => {
  if (props.drive.smart_passed === true) return { label: 'Passed', icon: ShieldCheck, style: 'bg-teal-500/20 text-teal-300' };
  if (props.drive.smart_passed === false) return { label: 'Failed', icon: ShieldAlert, style: 'bg-red-400/15 text-red-300' };
  return { label: 'Unknown', icon: null, style: 'bg-white/5 text-mist-400' };
});

// Amber and red only when a reading needs attention
function warnColor(value: number | null | undefined, warn: number, danger: number): string {
  if (value == null) return 'text-mist-400';
  if (value >= danger) return 'text-red-400';
  if (value >= warn) return 'text-amber-300';
  return 'text-white';
}

function show(value: number | null | undefined): string {
  return value == null ? '—' : value.toLocaleString();
}

const stats = computed(() => {
  const d = props.drive;
  return [
    { label: 'Temperature', value: show(d.temperature_celsius), unit: '°C', color: warnColor(d.temperature_celsius, 55, 70) },
    { label: 'Wear used', value: show(d.percentage_used), unit: '%', color: warnColor(d.percentage_used, 75, 90) },
    { label: 'Power on', value: show(d.power_on_hours), unit: 'h', color: 'text-white' },
    { label: 'Power cycles', value: show(d.power_cycle_count), unit: '', color: 'text-white' },
  ];
});

// Matched by name because the unit is part of it, and IDs differ between vendors
function gibAttribute(name: string): string | null {
  const attr = props.drive.ata_attributes?.find(a => a.name === name);
  return attr ? `${attr.raw_value.toLocaleString()} GiB` : null;
}

const hostReads = computed(() => gibAttribute('Host_Reads_GiB'));
const hostWrites = computed(() => gibAttribute('Host_Writes_GiB'));

// A threshold of 0 means the attribute can never trip
function isFailing(attr: SmartAttribute): boolean {
  return attr.thresh > 0 && attr.value <= attr.thresh;
}

const failingCount = computed(() => props.drive.ata_attributes?.filter(isFailing).length ?? 0);

// Decimal units, matching how drive capacities are advertised
function formatCapacity(bytes: number): string {
  return bytes >= 1e12 ? `${(bytes / 1e12).toFixed(1)} TB` : `${Math.round(bytes / 1e9)} GB`;
}
</script>
