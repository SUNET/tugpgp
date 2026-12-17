<script setup>
import { useRouter } from 'vue-router'
import { useAppStore } from '../stores/appStore'
import TButton from '../components/TButton.vue'
import successIcon from '../assets/icons/upload_success.svg'

const router = useRouter()
const store = useAppStore()

function goNext() {
  if (store.isBackupMode) {
    router.push('/pins/user')
  } else {
    router.push('/save-public')
  }
}
</script>

<template>
  <div class="upload-success-view" data-testid="upload-success-view">
    <div class="success-content" role="status" aria-live="polite">
      <img :src="successIcon" alt="" aria-hidden="true" class="success-icon" data-testid="upload-success-icon" />
      <div class="success-text">
        <h1 tabindex="-1" data-testid="upload-success-heading">Upload Successful</h1>
        <p class="message" data-testid="upload-success-message">Upload successful. Click next to continue.</p>
      </div>
    </div>

    <div class="actions">
      <TButton text="Next" @click="goNext" data-testid="btn-upload-success-next" />
    </div>
  </div>
</template>

<style scoped>
.upload-success-view {
  flex: 1;
  display: flex;
  flex-direction: column;
  padding: 40px 40px 20px 100px;
}

.success-content {
  display: flex;
  align-items: center;
  gap: 24px;
  margin-bottom: 32px;
}

.success-icon {
  width: 64px;
  height: 64px;
  flex-shrink: 0;
}

.success-text h1 {
  font-size: var(--font-size-large);
  margin-bottom: 8px;
}

.message {
  font-size: var(--font-size-normal);
}

.actions {
  margin-top: auto;
  display: flex;
  justify-content: flex-end;
}
</style>
