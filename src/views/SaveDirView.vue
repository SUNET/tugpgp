<script setup>
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { useAppStore } from '../stores/appStore'
import { open } from '@tauri-apps/plugin-dialog'
import { invoke } from '@tauri-apps/api/core'
import TButton from '../components/TButton.vue'

const props = defineProps({
  keyType: {
    type: String,
    required: true,
    validator: (value) => ['public', 'secret'].includes(value)
  }
})

const router = useRouter()
const store = useAppStore()

const selectedDir = ref('')
const errorMessage = ref('')
const saveSSH = ref(true)

const isPublic = computed(() => props.keyType === 'public')
const title = computed(() => isPublic.value ? 'Save Public Key' : 'Save Secret Key')
const fingerprint = computed(() => store.keyData.fingerprint.replace(/\s/g, ''))
const filename = computed(() => isPublic.value ? `${fingerprint.value}.pub` : `${fingerprint.value}.sec`)
const sshFilename = computed(() => `${fingerprint.value}_ssh.pub`)
const hasSSHKey = computed(() => isPublic.value && store.keyData.sshPublicKey && !store.keyData.sshPublicKey.includes('not available'))

async function selectDirectory() {
  try {
    const dir = await open({
      directory: true,
      title: 'Select directory to save key'
    })
    if (dir) {
      selectedDir.value = dir
    }
  } catch (error) {
    errorMessage.value = 'Error selecting directory'
  }
}

async function saveKey() {
  errorMessage.value = ''
  const dirPath = selectedDir.value.trim()

  if (!dirPath) {
    errorMessage.value = 'Please select a directory first'
    return
  }

  try {
    const content = isPublic.value ? store.keyData.publicKey : store.keyData.secretKey
    await invoke('save_key_to_file', {
      dirPath,
      filename: filename.value,
      content: content
    })

    // Also save SSH key if checked and available
    if (isPublic.value && saveSSH.value && hasSSHKey.value) {
      await invoke('save_key_to_file', {
        dirPath,
        filename: sshFilename.value,
        content: store.keyData.sshPublicKey
      })
    }

    goNext()
  } catch (error) {
    errorMessage.value = `Error saving key: ${error}`
  }
}

function skip() {
  goNext()
}

function goNext() {
  if (isPublic.value) {
    if (store.allowSecretSave) {
      router.push('/save-secret')
    } else {
      router.push('/pins/user')
    }
  } else {
    router.push('/pins/user')
  }
}
</script>

<template>
  <div class="save-dir-view" data-testid="save-dir-view">
    <h1 tabindex="-1" data-testid="save-dir-heading">{{ title }}</h1>

    <div class="form-group">
      <label for="save-dir-input">Directory</label>
      <div class="dir-selector">
        <input
          id="save-dir-input"
          type="text"
          v-model="selectedDir"
          placeholder="Enter or browse for a directory"
          class="dir-input"
          :aria-invalid="errorMessage ? 'true' : undefined"
          :aria-describedby="errorMessage ? 'save-dir-error' : undefined"
          data-testid="input-save-dir"
        />
        <TButton text="Browse" @click="selectDirectory" data-testid="btn-browse-dir" />
      </div>
    </div>

    <div aria-live="polite">
      <div v-if="selectedDir.trim()" class="file-preview" data-testid="save-file-preview">
        <p>File will be saved as: <strong data-testid="save-filename">{{ filename }}</strong></p>
        <div v-if="hasSSHKey" class="ssh-option">
          <label class="checkbox-label">
            <input type="checkbox" v-model="saveSSH" data-testid="checkbox-ssh" />
            <span>Also save SSH public key as <strong>{{ sshFilename }}</strong></span>
          </label>
        </div>
      </div>
    </div>

    <p v-if="errorMessage" id="save-dir-error" role="alert" class="error-message" data-testid="save-dir-error">{{ errorMessage }}</p>

    <div class="actions">
      <TButton v-if="!isPublic" text="Skip" variant="orange" @click="skip" data-testid="btn-skip-save" />
      <TButton text="Save" @click="saveKey" :disabled="!selectedDir.trim()" data-testid="btn-save-key" />
    </div>
  </div>
</template>

<style scoped>
.save-dir-view {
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

.dir-selector {
  display: flex;
  gap: 12px;
  align-items: center;
}

.dir-input {
  flex: 1;
  padding: 12px 16px;
  border: 2px solid #ddd;
  border-radius: var(--input-radius);
  font-size: var(--font-size-normal);
  background-color: white;
}

.file-preview {
  background-color: #f5f5f5;
  padding: 16px;
  border-radius: 8px;
  margin-bottom: 24px;
}

.ssh-option {
  margin-top: 12px;
}

.checkbox-label {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  font-size: var(--font-size-small);
}

.checkbox-label input[type="checkbox"] {
  width: 18px;
  height: 18px;
  cursor: pointer;
}

.error-message {
  color: var(--color-error);
  margin-bottom: 16px;
}

.actions {
  display: flex;
  gap: 16px;
  margin-top: auto;
  justify-content: flex-end;
}
</style>
