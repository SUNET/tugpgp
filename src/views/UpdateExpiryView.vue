<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAppStore } from '../stores/appStore'
import { open } from '@tauri-apps/plugin-dialog'
import { invoke } from '@tauri-apps/api/core'
import TButton from '../components/TButton.vue'
import DatePicker from '../components/DatePicker.vue'

const router = useRouter()
const store = useAppStore()

const keyPath = ref('')
const newDate = ref('')
const errorMessage = ref('')
const invalidField = ref('')

// Set minimum date to tomorrow
const today = new Date()
today.setDate(today.getDate() + 1)
const minDate = today.toISOString().split('T')[0]

async function selectFile() {
  try {
    const file = await open({
      title: 'Select public key file',
      filters: [{ name: 'Public Key', extensions: ['pub', 'asc'] }]
    })
    if (file) {
      keyPath.value = file
    }
  } catch (error) {
    errorMessage.value = 'Error selecting file'
  }
}

async function goNext() {
  errorMessage.value = ''
  invalidField.value = ''
  const trimmedPath = keyPath.value.trim()

  if (!trimmedPath) {
    errorMessage.value = 'Please select a public key file'
    invalidField.value = 'keyPath'
    return
  }

  if (!newDate.value) {
    errorMessage.value = 'Please enter a new expiry date'
    invalidField.value = 'newDate'
    return
  }

  // Date picker already provides YYYY-MM-DD format

  try {
    const parsedData = await invoke('parse_public_key', {
      filePath: trimmedPath
    })
    store.setExpiryData(trimmedPath, newDate.value, parsedData)
    router.push('/expiry-pin')
  } catch (error) {
    errorMessage.value = `Error parsing key: ${error}`
    invalidField.value = 'keyPath'
  }
}
</script>

<template>
  <div class="update-expiry-view" data-testid="update-expiry-view">
    <h1 tabindex="-1" data-testid="update-expiry-heading">Update Key Expiry</h1>

    <div class="form-group">
      <label for="expiry-key-path">Public Key File</label>
      <div class="file-selector">
        <input
          id="expiry-key-path"
          type="text"
          v-model="keyPath"
          placeholder="Enter or browse for a public key file"
          class="file-input"
          :aria-invalid="invalidField === 'keyPath' ? 'true' : undefined"
          :aria-describedby="invalidField === 'keyPath' && errorMessage ? 'update-expiry-error' : undefined"
          data-testid="input-key-path"
        />
        <TButton text="Browse" @click="selectFile" data-testid="btn-browse-key" />
      </div>
    </div>

    <div class="form-group">
      <label id="expiry-date-label" for="expiry-date-input">New Expiry Date</label>
      <DatePicker
        id="expiry-date-input"
        v-model="newDate"
        :min-date="minDate"
        aria-labelledby="expiry-date-label"
        aria-describedby="expiry-date-hint"
        data-testid="datepicker-expiry"
      />
      <span id="expiry-date-hint" class="hint">Select the new expiry date</span>
    </div>

    <p v-if="errorMessage" id="update-expiry-error" role="alert" class="error-message" data-testid="update-expiry-error">{{ errorMessage }}</p>

    <div class="actions">
      <TButton text="Next" @click="goNext" data-testid="btn-expiry-next" />
    </div>
  </div>
</template>

<style scoped>
.update-expiry-view {
  flex: 1;
  display: flex;
  flex-direction: column;
  padding: 40px 40px 20px 100px;
}

h1 {
  font-size: var(--font-size-large);
  margin-bottom: 24px;
}

.form-group {
  margin-bottom: 24px;
}

.form-group label {
  display: block;
  font-weight: 500;
  margin-bottom: 8px;
  font-size: var(--font-size-small);
}

.file-selector {
  display: flex;
  gap: 12px;
  align-items: center;
}

.file-input {
  flex: 1;
  padding: 12px 16px;
  border: 2px solid #ddd;
  border-radius: var(--input-radius);
  font-size: var(--font-size-normal);
  background-color: white;
}

.hint {
  display: block;
  font-size: var(--font-size-small);
  color: var(--color-text-light);
  margin-top: 4px;
}

.error-message {
  color: var(--color-error);
  margin-bottom: 16px;
}

.actions {
  margin-top: auto;
  display: flex;
  justify-content: flex-end;
}
</style>
