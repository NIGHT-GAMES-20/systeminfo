<template>
  <div class="bg-mist-700/30 w-full min-w-0 h-auto py-5 px-10 flex flex-col gap-4 backdrop-blur-sm text-white rounded-xl">
    <!-- Header + Controls -->
    <div class="flex flex-wrap items-center justify-between gap-3">
      <div class="flex items-center gap-3">
        <span class="text-xl font-semibold text-amber-50">Processes</span>
        <span class="rounded bg-black/20 px-2 py-0.5 font-mono text-xs text-mist-400">
          {{ filteredProcesses.length }} shown
        </span>
      </div>

      <div class="flex flex-wrap items-center gap-2">
        <!-- Client-side filter (preserves backend sort order) -->
        <input
          v-model="search"
          type="text"
          placeholder="Filter list..."
          class="w-40 rounded-lg border border-white/5 bg-black/20 px-3 py-1.5 text-xs text-white placeholder-mist-400 outline-none focus:border-amber-400/50"
        />

        <!-- Backend Config Form -->
        <form
          @submit.prevent="updateConfig"
          class="flex flex-wrap items-center gap-2 rounded-lg border border-white/5 bg-black/20 px-2.5 py-1 text-xs"
        >
          <label class="flex items-center gap-1.5 text-mist-400">
            <span>Sort</span>
            <select
              v-model="sort"
              class="rounded bg-black/40 px-2 py-1 text-xs text-white outline-none scheme-dark focus:ring-1 focus:ring-amber-400/50"
            >
              <option v-for="opt in sortOptions" :key="opt.value" :value="opt.value">
                {{ opt.label }}
              </option>
            </select>
          </label>

          <label class="flex items-center gap-1.5 text-mist-400">
            <span>Count</span>
            <input
              v-model.number="count"
              type="number"
              min="1"
              class="w-16 rounded bg-black/40 px-2 py-1 font-mono text-xs text-white outline-none scheme-dark focus:ring-1 focus:ring-amber-400/50"
            />
          </label>

          <button
            type="submit"
            :disabled="isUpdating"
            class="rounded-md bg-amber-400/20 px-2.5 py-1 font-semibold text-amber-400 transition-colors hover:bg-amber-400/30 disabled:opacity-50"
          >
            {{ isUpdating ? 'Updating...' : 'Apply' }}
          </button>
        </form>
      </div>
    </div>

    <!-- Feedback Banner -->
    <div
      v-if="feedback"
      :class="[
        'rounded-lg border px-3 py-2 text-xs',
        feedback.ok
          ? 'border-emerald-500/20 bg-emerald-500/10 text-emerald-400'
          : 'border-red-500/20 bg-red-500/10 text-red-400'
      ]"
    >
      {{ feedback.text }}
    </div>

    <!-- Selected Process Details Panel -->
    <div
      v-if="activeProcess"
      class="flex flex-col gap-4 rounded-xl border border-amber-400/20 bg-black/30 p-5"
    >
      <!-- Top Bar -->
      <div class="flex flex-wrap items-start justify-between gap-3">
        <div class="flex min-w-0 flex-wrap items-center gap-2.5">
          <span class="truncate text-lg font-semibold text-amber-50">
            {{ activeProcess.name.trim() }}
          </span>
          <span class="rounded bg-black/40 px-2 py-0.5 font-mono text-xs text-mist-400">
            PID {{ activeProcess.pid }}
          </span>
          <span
            :class="[
              'inline-flex items-center gap-1.5 rounded px-2 py-0.5 text-xs font-medium',
              activeProcess.status === 'Runnable'
                ? 'bg-emerald-500/15 text-emerald-400'
                : 'bg-black/40 text-mist-400'
            ]"
          >
            <span
              :class="[
                'h-1.5 w-1.5 rounded-full',
                activeProcess.status === 'Runnable' ? 'bg-emerald-400' : 'bg-mist-400'
              ]"
            />
            {{ activeProcess.status }}
          </span>
          <span
            v-if="isProcessStale"
            class="rounded bg-amber-500/15 px-2 py-0.5 text-xs text-amber-300"
          >
            Not in current top list
          </span>
        </div>

        <button
          type="button"
          @click="closeDetails"
          class="rounded-md bg-white/5 px-2.5 py-1 text-xs text-mist-400 transition-colors hover:bg-white/10 hover:text-white"
        >
          Close ✕
        </button>
      </div>

      <!-- Live CPU & RAM Graphs -->
      <div class="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <div class="flex flex-col gap-3 rounded-lg border border-white/5 bg-black/20 p-4">
          <LineChart
            :key="`cpu-${activeProcess.pid}`"
            title="CPU Usage"
            :latest-value="Number(activeProcess.cpu_usage.toFixed(2))"
            unit="%"
            class="h-40 w-full mb-10"
            titleClass="text-lg text-amber-400"
            subtextClass="hidden"
            valueClass="text-lg text-amber-400 font-mono font-bold"
            strokeClass="text-amber-400"
          />
        </div>

        <div class="flex flex-col gap-3 rounded-lg border border-white/5 bg-black/20 p-4">
          <LineChart
            :key="`ram-${activeProcess.pid}`"
            title="RAM Usage"
            :latest-value="Number(activeProcess.memory_mb.toFixed(2))"
            unit=" MB"
            class="h-40 w-full mb-10"
            titleClass="text-lg text-amber-400"
            subtextClass="hidden"
            valueClass="text-lg text-amber-400 font-mono font-bold"
            strokeClass="text-amber-400"
          />
        </div>
      </div>

      <!-- All Process Metadata -->
      <div class="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-6">
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">PID</div>
          <div class="mt-1 font-mono text-sm font-semibold text-white">{{ activeProcess.pid }}</div>
        </div>
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">User</div>
          <div class="mt-1 truncate font-mono text-sm font-semibold text-white">{{ activeProcess.user }}</div>
        </div>
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">CPU</div>
          <div class="mt-1 font-mono text-sm font-bold text-amber-400">{{ activeProcess.cpu_usage.toFixed(2) }}%</div>
        </div>
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">Memory</div>
          <div class="mt-1 font-mono text-sm font-semibold text-white">{{ formatMemory(activeProcess.memory_mb) }}</div>
        </div>
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">Memory (Bytes)</div>
          <div class="mt-1 truncate font-mono text-xs text-mist-400">{{ activeProcess.memory_bytes.toLocaleString() }} B</div>
        </div>
        <div class="rounded-lg border border-white/5 bg-black/20 p-3">
          <div class="text-[11px] uppercase tracking-wider text-mist-400">Runtime</div>
          <div class="mt-1 font-mono text-sm font-semibold text-white">
            {{ formatRuntime(activeProcess.run_time_secs) }}
            <span class="block text-[11px] font-normal text-mist-400">{{ activeProcess.run_time_secs }}s</span>
          </div>
        </div>
      </div>

      <!-- Full Command -->
      <div class="flex flex-col gap-1.5 rounded-lg border border-white/5 bg-black/20 p-3">
        <div class="flex items-center justify-between">
          <span class="text-[11px] uppercase tracking-wider text-mist-400">Command</span>
          <button
            type="button"
            @click="copyCommand(activeProcess.command)"
            class="rounded bg-white/5 px-2 py-0.5 text-[11px] text-mist-400 transition-colors hover:bg-white/10 hover:text-white"
          >
            {{ copied ? 'Copied!' : 'Copy' }}
          </button>
        </div>
        <code class="break-all font-mono text-xs leading-relaxed text-amber-50/90">
          {{ activeProcess.command }}
        </code>
      </div>
    </div>

    <!-- Process Table -->
    <div class="overflow-x-auto rounded-xl border border-white/5 bg-black/20">
      <table class="w-full min-w-180 table-fixed text-left text-sm">
        <thead class="border-b border-white/5 text-xs uppercase tracking-wider text-mist-400">
          <tr>
            <th class="w-20 px-4 py-3 font-medium">PID</th>
            <th class="w-48 px-4 py-3 font-medium">Process</th>
            <th class="w-28 px-4 py-3 font-medium">User</th>
            <th class="w-28 px-4 py-3 font-medium">Status</th>
            <th class="w-28 px-4 py-3 text-right font-medium">CPU</th>
            <th class="w-28 px-4 py-3 text-right font-medium">Memory</th>
            <th class="w-24 px-4 py-3 text-right font-medium">Runtime</th>
          </tr>
        </thead>
        <tbody class="divide-y divide-white/5">
          <tr
            v-for="proc in filteredProcesses"
            :key="proc.pid"
            @click="selectProcess(proc)"
            :class="[
              'cursor-pointer transition-colors hover:bg-white/5',
              selectedPid === proc.pid ? 'bg-amber-400/10' : ''
            ]"
          >
            <td class="px-4 py-3 font-mono text-xs text-mist-400">
              {{ proc.pid }}
            </td>

            <td class="px-4 py-3">
              <div class="flex min-w-0 flex-col">
                <span class="truncate font-semibold text-white">{{ proc.name.trim() }}</span>
                <span
                  class="truncate font-mono text-[11px] text-mist-400"
                  :title="proc.command"
                >
                  {{ proc.command }}
                </span>
              </div>
            </td>

            <td class="truncate px-4 py-3 text-xs text-mist-400">
              {{ proc.user }}
            </td>

            <td class="px-4 py-3">
              <span
                :class="[
                  'inline-flex items-center gap-1.5 rounded px-2 py-0.5 text-xs font-medium',
                  proc.status === 'Runnable'
                    ? 'bg-emerald-500/15 text-emerald-400'
                    : 'bg-black/30 text-mist-400'
                ]"
              >
                <span
                  :class="[
                    'h-1.5 w-1.5 rounded-full',
                    proc.status === 'Runnable' ? 'bg-emerald-400' : 'bg-mist-400'
                  ]"
                />
                {{ proc.status }}
              </span>
            </td>

            <td class="px-4 py-3 text-right font-mono text-sm font-bold text-amber-400">
              {{ proc.cpu_usage.toFixed(1) }}%
            </td>

            <td class="px-4 py-3 text-right font-mono text-xs text-white">
              {{ formatMemory(proc.memory_mb) }}
            </td>

            <td class="px-4 py-3 text-right font-mono text-xs text-mist-400">
              {{ formatRuntime(proc.run_time_secs) }}
            </td>
          </tr>

          <tr v-if="filteredProcesses.length === 0">
            <td colspan="7" class="px-4 py-8 text-center text-xs text-mist-400">
              No matching processes found.
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, ref, watch } from 'vue';
import { useSystemMetrics } from '../composables/useSystemMetrics';
import LineChart from './LineChart.vue';

const { processes } = useSystemMetrics();

type ProcessItem = (typeof processes.value)[number];

const urlName = localStorage.getItem('selected_node') ?? 'default';
const urls = JSON.parse(localStorage.getItem('available_nodes') ?? '{"default": "/systeminfo/api"}');
const url = urls[urlName];

const PROCESSES_CONFIG_URL = `${url}/set-processes-config`;

const sortOptions = [
  { label: 'CPU', value: 'Cpu' },
  { label: 'Memory', value: 'Memory' },
  { label: 'PID', value: 'Pid' },
  { label: 'Runtime', value: 'RunTime' },
] as const;

type SortOption = (typeof sortOptions)[number]['value'];

interface JsonResponse {
  ok: boolean;
  message: string | null;
  error: string | null;
}

const search = ref('');
const count = ref(10);
const sort = ref<SortOption>('Cpu');
const isUpdating = ref(false);
const feedback = ref<{ ok: boolean; text: string } | null>(null);
let feedbackTimer: ReturnType<typeof setTimeout> | null = null;

// Selected process state
const selectedPid = ref<number | null>(null);
const lastKnownProcess = ref<ProcessItem | null>(null);
const copied = ref(false);

const liveSelectedProcess = computed(() =>
  selectedPid.value === null
    ? null
    : processes.value.find((p) => p.pid === selectedPid.value) ?? null
);

watch(liveSelectedProcess, (proc) => {
  if (proc) lastKnownProcess.value = proc;
});

const activeProcess = computed(() => liveSelectedProcess.value ?? lastKnownProcess.value);
const isProcessStale = computed(() => selectedPid.value !== null && liveSelectedProcess.value === null);

const selectProcess = (proc: ProcessItem) => {
  if (selectedPid.value === proc.pid) {
    closeDetails();
    return;
  }
  selectedPid.value = proc.pid;
  lastKnownProcess.value = proc;
  copied.value = false;
};

const closeDetails = () => {
  selectedPid.value = null;
  lastKnownProcess.value = null;
  copied.value = false;
};

const copyCommand = async (cmd: string) => {
  try {
    await navigator.clipboard.writeText(cmd);
    copied.value = true;
    setTimeout(() => {
      copied.value = false;
    }, 2000);
  } catch {
    // Clipboard unavailable
  }
};

const showFeedback = (ok: boolean, text: string) => {
  feedback.value = { ok, text };
  if (feedbackTimer) clearTimeout(feedbackTimer);
  feedbackTimer = setTimeout(() => {
    feedback.value = null;
  }, 4000);
};

const updateConfig = async () => {
  if (!Number.isInteger(count.value) || count.value <= 0) {
    showFeedback(false, 'Process count must be greater than 0.');
    return;
  }

  isUpdating.value = true;
  try {
    const res = await fetch(PROCESSES_CONFIG_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        count: count.value,
        sort: sort.value,
      }),
    });

    const data: JsonResponse = await res.json();

    if (data.ok) {
      showFeedback(true, data.message ?? 'Processes config updated.');
    } else {
      showFeedback(false, data.error ?? 'Failed to update processes config.');
    }
  } catch (err) {
    showFeedback(false, err instanceof Error ? err.message : 'Request failed.');
  } finally {
    isUpdating.value = false;
  }
};

const filteredProcesses = computed(() => {
  const q = search.value.trim().toLowerCase();
  if (!q) return processes.value;

  return processes.value.filter(
    (p) =>
      p.name.toLowerCase().includes(q) ||
      p.user.toLowerCase().includes(q) ||
      p.command.toLowerCase().includes(q) ||
      String(p.pid).includes(q)
  );
});

const formatMemory = (mb: number) => {
  if (mb >= 1024) return `${(mb / 1024).toFixed(2)} GB`;
  return `${mb.toFixed(1)} MB`;
};

const formatRuntime = (secs: number) => {
  const h = Math.floor(secs / 3600);
  const m = Math.floor((secs % 3600) / 60);
  const s = secs % 60;
  if (h > 0) return `${h}h ${m}m`;
  if (m > 0) return `${m}m ${s}s`;
  return `${s}s`;
};
</script>
