<script setup>
import { nextTick, onMounted, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import SidebarLayout from './components/SidebarLayout.vue'

const route = useRoute()
const router = useRouter()

async function focusPageHeading() {
  await nextTick()
  const heading = document.querySelector('main h1')
  if (heading) {
    if (!heading.hasAttribute('tabindex')) {
      heading.setAttribute('tabindex', '-1')
    }
    heading.focus()
  }
}

onMounted(async () => {
  await router.isReady()
  await focusPageHeading()
})

watch(
  () => route.fullPath,
  () => {
    focusPageHeading()
  },
  { flush: 'post' }
)
</script>

<template>
  <SidebarLayout>
    <router-view :key="$route.path" />
  </SidebarLayout>
</template>
