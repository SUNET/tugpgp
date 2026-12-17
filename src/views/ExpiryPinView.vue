<script setup>
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { useAppStore } from '../stores/appStore'
import { invoke } from '@tauri-apps/api/core'
import TButton from '../components/TButton.vue'
import PinEntry from '../components/PinEntry.vue'

const router = useRouter()
const store = useAppStore()

const pin = ref('')
const errorMessage = ref('')
const isUpdating = ref(false)

const keyData = computed(() => store.expiry.parsedData)

// Format date as YYYY/MM/DD for display
const formattedNewDate = computed(() => {
  if (!store.expiry.newDate) return ''
  return store.expiry.newDate.replace(/-/g, '/')
})

async function updateExpiry() {
  errorMessage.value = ''

  if (!pin.value) {
    errorMessage.value = 'Please enter your Yubikey PIN'
    return
  }

  isUpdating.value = true

  try {
    const updatedPath = await invoke('update_key_expiry', {
      keyPath: store.expiry.keyPath,
      newDate: store.expiry.newDate,
      pin: pin.value
    })
    store.setUpdatedFilePath(updatedPath)
    router.push('/update-success')
  } catch (error) {
    errorMessage.value = error.toString()
  } finally {
    isUpdating.value = false
  }
}
</script>

<template>
  <div class="expiry-pin-view" data-testid="expiry-pin-view">
    <h1 tabindex="-1" data-testid="expiry-pin-heading">Confirm Expiry Update</h1>

    <div v-if="keyData" class="key-info" data-testid="expiry-key-info">
      <h2>Key Information</h2>

      <table class="info-table" aria-label="Key information" data-testid="expiry-info-table">
        <tbody>
          <tr v-for="(uid, index) in keyData.userIds.filter(u => !u.revoked)" :key="uid.value">
            <th scope="row">
              <span v-if="index === 0">User ID</span>
              <span v-else class="sr-only">Additional User ID</span>
            </th>
            <td data-testid="expiry-uid">{{ uid.value }}</td>
          </tr>
          <tr>
            <th scope="row">Fingerprint</th>
            <td class="monospace" data-testid="expiry-fingerprint">{{ keyData.fingerprint }}</td>
          </tr>
          <tr>
            <th scope="row">Current Expiry</th>
            <td data-testid="expiry-current">{{ keyData.expiry }}</td>
          </tr>
          <tr>
            <th scope="row">New Expiry</th>
            <td data-testid="expiry-new">{{ formattedNewDate }}</td>
          </tr>
        </tbody>
      </table>

      <h3>Subkeys</h3>
      <table class="subkeys-table" aria-label="Subkeys" data-testid="expiry-subkeys-table">
        <thead>
          <tr>
            <th scope="col">Type</th>
            <th scope="col">Fingerprint</th>
            <th scope="col">Expiry</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="subkey in keyData.subkeys" :key="subkey.fingerprint" data-testid="expiry-subkey-row">
            <td data-testid="expiry-subkey-type">{{ subkey.keyType }}</td>
            <td class="monospace" data-testid="expiry-subkey-fp">{{ subkey.fingerprint }}</td>
            <td data-testid="expiry-subkey-expiry">{{ subkey.expiry }}</td>
          </tr>
        </tbody>
      </table>
    </div>

    <div class="form-group">
      <label for="expiry-pin-input">Yubikey PIN</label>
      <PinEntry
        id="expiry-pin-input"
        v-model="pin"
        placeholder="Enter Yubikey PIN"
        name="expiry-pin"
        aria-describedby="expiry-pin-hint"
        :aria-invalid="Boolean(errorMessage)"
        data-testid="pin-expiry"
      />
      <span id="expiry-pin-hint" class="hint">Touch the Yubikey when it starts flashing</span>
    </div>

    <p v-if="isUpdating" role="status" aria-live="polite" class="status-message" data-testid="expiry-pin-status">
      Updating key expiry... Touch your Yubikey if prompted.
    </p>

    <p v-if="errorMessage" role="alert" class="error-message" data-testid="expiry-pin-error">{{ errorMessage }}</p>

    <div class="actions">
      <TButton
        text="Update"
        @click="updateExpiry"
        :disabled="isUpdating"
        :aria-busy="String(isUpdating)"
        data-testid="btn-expiry-update"
      />
    </div>
  </div>
</template>

<style scoped>
.expiry-pin-view {
  flex: 1;
  display: flex;
  flex-direction: column;
  padding: 40px 40px 20px 100px;
}

h1 {
  font-size: var(--font-size-large);
  margin-bottom: 24px;
}

h2 {
  font-size: var(--font-size-normal);
  margin-bottom: 16px;
}

h3 {
  font-size: var(--font-size-small);
  margin-top: 24px;
  margin-bottom: 12px;
}

.key-info {
  background-color: #f5f5f5;
  padding: 20px;
  border-radius: 8px;
  margin-bottom: 24px;
}

.info-table {
  width: 100%;
  border-collapse: collapse;
}

.info-table th {
  text-align: left;
  padding: 8px 12px 8px 0;
  font-weight: 500;
  width: 120px;
  font-size: var(--font-size-small);
}

.info-table td {
  padding: 8px 0;
  font-size: var(--font-size-small);
}

.subkeys-table {
  width: 100%;
  border-collapse: collapse;
  font-size: var(--font-size-small);
}

.subkeys-table th,
.subkeys-table td {
  text-align: left;
  padding: 8px 12px 8px 0;
}

.subkeys-table th {
  font-weight: 500;
  border-bottom: 1px solid #ddd;
}

.monospace {
  font-family: monospace;
  font-size: 12px;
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

.hint {
  display: block;
  font-size: var(--font-size-small);
  color: var(--color-text-light);
  margin-top: 4px;
}

.status-message {
  color: var(--color-text);
  margin-bottom: 16px;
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
