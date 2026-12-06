<template>
  <!-- Single wrapper element. Only the width and the labels change between states -->
  <div
    class="sticky top-0 h-screen bg-mist-800/30 flex flex-col p-2 transition-all duration-200 ease-in-out overflow-hidden"
    :class="showExtendedLeftPanel ? 'w-40' : 'w-13'"
  >
    <button
      type="button"
      class="self-end shrink-0"
      :class="[buttonBase, idle, 'w-9 justify-center']"
      :aria-label="showExtendedLeftPanel ? 'Collapse panel' : 'Expand panel'"
      :aria-expanded="showExtendedLeftPanel"
      @click="panelControl"
    >
      <component :is="showExtendedLeftPanel ? PanelLeftClose : PanelLeftOpen" :size="20" />
    </button>

    <!-- Sections: switch the main view -->
    <nav class="mt-20 min-h-0 overflow-y-auto overflow-x-hidden">
      <ul class="list-none flex flex-col gap-2">
        <li v-for="item in menuItems" :key="item.id">
          <button
            type="button"
            :class="[buttonBase, item.id === props.selected ? active : idle, 'w-full']"
            :aria-current="item.id === props.selected ? 'page' : undefined"
            :aria-label="item.label"
            :title="showExtendedLeftPanel ? undefined : item.label"
            @click="emit('selected', item.id)"
          >
            <component :is="item.icon" :size="18" class="shrink-0" />
            <span v-if="showExtendedLeftPanel">{{ item.label }}</span>
          </button>
        </li>
      </ul>
    </nav>

    <!-- Utilities: open modals. Set apart by position, not by colour -->
    <ul class="list-none flex flex-col gap-2 mt-auto shrink-0 border-t border-mist-300/15 pt-2">
      <li v-for="item in modalItems" :key="item.label">
        <button
          type="button"
          :class="[buttonBase, idle, 'w-full']"
          aria-haspopup="dialog"
          :aria-label="item.label"
          :title="showExtendedLeftPanel ? undefined : item.label"
          @click="item.open"
        >
          <component :is="item.icon" :size="18" class="shrink-0" />
          <span v-if="showExtendedLeftPanel">{{ item.label }}</span>
        </button>
      </li>
    </ul>

    <!-- One instance each, outside the buttons so clicks inside a modal can't re-trigger them -->
    <NodeModal :isOpen="node_modal_open" @exit="node_modal_open = false" />
    <SettingsModal :isOpen="settings_modal_open" @exit="settings_modal_open = false" />
  </div>
</template>

<script setup lang="ts">
import { PanelLeftClose, PanelLeftOpen, Cpu, MemoryStick, Gpu, HardDrive, DiagramFlowHorizontal, Network, Settings, GraphStar } from '@lucide/vue';
import { ref, watch } from 'vue';
import NodeModal from './NodeModal.vue';
import SettingsModal from './SettingsModal.vue';

const emit = defineEmits<{
  selected: [id: string]
}>()

const props = defineProps<{
  selected: string
}>()

const node_modal_open = ref(false)
const settings_modal_open = ref(false)

const stored = localStorage.getItem('panel_extended');
const showExtendedLeftPanel = ref(stored === null ? true : stored === 'true');

watch(showExtendedLeftPanel, (val) => {
  localStorage.setItem('panel_extended', String(val));
});

// Shared button styles, so every item has the same size, shape and states.
// px-2.25 centres an 18px icon in the collapsed panel, so icons don't shift on toggle.
const buttonBase = 'flex h-9 items-center gap-3 px-2.25 rounded-lg whitespace-nowrap cursor-pointer transition-colors focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-teal-400';
const idle = 'text-mist-400 hover:bg-mist-300/10 hover:text-mist-100';
const active = 'bg-teal-500/20 text-teal-300';

const menuItems = [
  { id: 'cpu', label: 'CPU', icon: Cpu },
  { id: 'ram', label: 'RAM', icon: MemoryStick },
  { id: 'gpu', label: 'GPU', icon: Gpu },
  { id: 'drives', label: 'Drives', icon: HardDrive },
  { id: 'network', label: 'Networks', icon: Network },
  { id: 'processes', label: 'Processes', icon: DiagramFlowHorizontal }
];

const modalItems = [
  { label: 'Nodes', icon: GraphStar, open: () => { node_modal_open.value = true } },
  { label: 'Settings', icon: Settings, open: () => { settings_modal_open.value = true } }
];

function panelControl() : void {
  showExtendedLeftPanel.value = !showExtendedLeftPanel.value
}
</script>
