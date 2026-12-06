<template>
  <div class="bg-mist-700/30 w-full min-w-0 h-auto py-5 px-10 flex flex-col justify-between gap-4 backdrop-blur-sm text-white rounded-xl">
    <span class="text-xl font-semibold text-amber-50">Network</span>

    <!-- Single grid container outside the loop -->
    <div class="grid grid-cols-2 gap-4">
      <div
        v-for="network in activeNetworks"
        :key="network.name"
        class="flex min-w-0 flex-col gap-4 rounded-xl bg-black/20 p-4"
      >
        <div class="flex  min-w-0 flex-row justify-between">
          <span class="truncate font-semibold">{{ network.name }}</span>
          <span class="truncate text-xs text-mist-400 bg-black/20 p-1 rounded"> Speed: {{network.speed_mbps}} Mbps</span>
        </div>
        <div class="mt-2 grid grid-cols-2 gap-4 lg:grid-cols-2 min-[1900px]:grid-cols-4">
          <div class="flex flex-col gap-3 rounded-lg border border-white/5 bg-black/20 p-4">
            <LineChart
              title="TX"
              :latest-value="Number((network.tx_bytes_per_sec / 1024).toFixed(3))"
              unit=" KB/s"
              class="h-40 w-full mb-10"
              titleClass="text-lg text-amber-400"
              subtextClass="hidden"
              valueClass="text-lg text-amber-400 font-mono font-bold"
              strokeClass="text-amber-400"
            />
          </div>
          <div class="flex flex-col gap-3 rounded-lg border border-white/5 bg-black/20 p-4">
            <LineChart
              title="RX"
              :latest-value="Number((network.rx_bytes_per_sec / 1024 ).toFixed(3))"
              unit=" KB/s"
              class="h-40 w-full mb-10"
              titleClass="text-lg text-amber-400"
              subtextClass="hidden"
              valueClass="text-lg text-amber-400 font-mono font-bold"
              strokeClass="text-amber-400"
            />
          </div>
          <span class="truncate text-xs text-mist-400"> TX bytes: {{Number((network.tx_bytes / 1024 / 1024 ).toFixed(3))}} MB</span>
          <span class="truncate text-xs text-mist-400"> RX bytes: {{Number((network.rx_bytes / 1024 / 1024 ).toFixed(3))}} MB</span>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import { useSystemMetrics } from '../composables/useSystemMetrics';
import LineChart from './LineChart.vue';

const { networks } = useSystemMetrics();

const activeNetworks = computed(() =>
  networks.value.filter((n) => n.tx_bytes && n.rx_bytes)
);
</script>
