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
    const keyData = await invoke('generate_key', {
      name: store.fullName,
      emails: store.emails,
      keyType: store.keyType
    })
    store.setKeyData(keyData)
    router.push('/yubikey')
  } catch (error) {
    store.setError(error.toString())
    router.push('/error')
  }
})
</script>

<template>
  <div class="spinner-view">
    <h1 class="sr-only" tabindex="-1">Generating Keys</h1>
    <WaitSpinner message="Generating keys..." data-testid="generating-spinner" />
  </div>
</template>

<style scoped>
.spinner-view {
  flex: 1;
  display: flex;
  flex-direction: column;
}
</style>
