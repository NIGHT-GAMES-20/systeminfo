<template>
  <div class="flex flex-row min-h-screen">
    <SideBar @selected="changeSelection" :selected="selected" />
    <div class="flex flex-1 flex-col w-full min-w-0">
      <ClimateSection/>
      <div class="flex flex-1 flex-col gap-5 pt-10 items-center w-full">
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'cpu'" :activeSection="selected" @section-enter="changeSelection">
          <CpuSection :url="url" />
        </SectionWrapper>
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'ram'" :activeSection="selected" @section-enter="changeSelection">
          <MemorySection />
        </SectionWrapper>
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'gpu'" :activeSection="selected" @section-enter="changeSelection">
          <GpuSection />
        </SectionWrapper>
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'drives'" :activeSection="selected" @section-enter="changeSelection">
          <DiskSection />
        </SectionWrapper>
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'network'" :activeSection="selected" @section-enter="changeSelection">
          <NetworkSection />
        </SectionWrapper>
        <SectionWrapper class="max-w-[calc(100%-8rem)]" :id="'processes'" :activeSection="selected" @section-enter="changeSelection">
          <ProcessesSection />
        </SectionWrapper>
      </div>
    </div>
  </div>
</template>


<script setup lang="ts">
import { ref, onMounted, onUnmounted } from 'vue'
import SideBar from './components/SideBar.vue'
import ClimateSection from './components/ClimateSection.vue';
import SectionWrapper from './components/SectionWrapper.vue';
import CpuSection from './components/CpuSection.vue';
import MemorySection from './components/MemorySection.vue';
import GpuSection from './components/GpuSection.vue';
import NetworkSection from './components/NetworkSection.vue';
import DiskSection from './components/DiskSection.vue';
import ProcessesSection from './components/ProcessesSection.vue';
import { useSystemMetrics } from './composables/useSystemMetrics';
import { useClimateMetrics } from './composables/useClimateMetrics';
import { type SmartArg } from './types/metrics'



const selected = ref("cpu")
const DEFAULT_RATE = 5 // seconds

const urlName = localStorage.getItem('selected_node') ?? "default"
const urls = JSON.parse(localStorage.getItem('available_nodes') ?? '{"default": "/systeminfo/api"}')
const url = urls[urlName]

const smart_args: SmartArg[] = JSON.parse(localStorage.getItem('smart_args') ?? '[]')

function changeSelection(id: string): void {
  selected.value = id;
  console.log(id)
}

// ?rate=1 in the URL > localStorage > default
function resolvePollingRate(): number {
  const fromUrl = new URLSearchParams(location.search).get('rate')
  const fromStorage = localStorage.getItem('polling_rate')
  const n = Number(fromUrl ?? fromStorage)
  return Number.isFinite(n) && n > 0 ? n : DEFAULT_RATE
}

let metricsTimer: number | undefined
let updatePollingRateTimer: number | undefined
let climateTimer: number | undefined

onMounted(async () => {
  const systemMetrics = useSystemMetrics()
  const climateMetrics = useClimateMetrics()
  const rate = resolvePollingRate()
  localStorage.setItem('polling_rate', String(rate))

  // Always tell the backend, so both sides agree even with an empty profile
  await systemMetrics.updatePollingRate(`${url}/set-interval`, rate)
  await systemMetrics.fetchMetrics(`${url}/metrics`)
  await climateMetrics.updateClimateMetrics()

  for (const arg of smart_args) {
    await systemMetrics.updateSmartArgs(`${url}/set-smart-args`, arg)
  }

  metricsTimer = window.setInterval(async () => {
  await systemMetrics.fetchMetrics(`${url}/metrics`)
  }, rate * 1000)

  updatePollingRateTimer = window.setInterval(async () => {
    await systemMetrics.updatePollingRate(`${url}/set-interval`, rate)
  }, 60 * 1000)

  climateTimer = window.setInterval(() => {
    climateMetrics.updateClimateMetrics()
  }, 10 * 60 * 1000)
})

onUnmounted(() => {
  clearInterval(metricsTimer)
  clearInterval(climateTimer)
  clearInterval(updatePollingRateTimer)
})

</script>
