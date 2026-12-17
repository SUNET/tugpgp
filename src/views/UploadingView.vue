<script setup>
import { onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useAppStore } from '../stores/appStore'
import { invoke } from '@tauri-apps/api/core'
import WaitSpinner from '../components/WaitSpinner.vue'

const router = useRouter()
const store = useAppStore()

onMounted(async () => {
  try {
    await invoke('upload_to_yubikey')
    router.push('/upload-success')
  } catch (error) {
    store.setError(error.toString())
    router.push('/error')
  }
})
</script>

<template>
  <div class="spinner-view">
    <h1 class="sr-only" tabindex="-1">Uploading to Yubikey</h1>
    <WaitSpinner message="Uploading to Yubikey..." data-testid="uploading-spinner" />
  </div>
</template>

<style scoped>
.spinner-view {
  flex: 1;
  display: flex;
  flex-direction: column;
}
</style>
