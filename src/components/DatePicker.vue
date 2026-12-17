<script setup>
import { ref, computed, nextTick, onMounted, onUnmounted, useId } from 'vue'

const props = defineProps({
  modelValue: {
    type: String,
    default: ''
  },
  minDate: {
    type: String,
    default: ''
  },
  id: {
    type: String,
    default: undefined
  },
  ariaLabelledby: {
    type: String,
    default: undefined
  },
  ariaDescribedby: {
    type: String,
    default: undefined
  }
})

const emit = defineEmits(['update:modelValue'])

const instanceId = useId()
const dialogId = computed(() => `${props.id || `datepicker-${instanceId}`}-dialog`)
const valueId = computed(() => `${props.id || `datepicker-${instanceId}`}-value`)
const computedLabelledby = computed(() =>
  props.ariaLabelledby ? `${props.ariaLabelledby} ${valueId.value}` : undefined
)

const isOpen = ref(false)
const pickerRef = ref(null)
const triggerRef = ref(null)
const currentMonth = ref(new Date())
const focusedDateStr = ref('')

// Parse the model value or use today
const selectedDate = computed(() => {
  if (props.modelValue) {
    return new Date(props.modelValue + 'T00:00:00')
  }
  return null
})

// Format display date as YYYY/MM/DD
const displayDate = computed(() => {
  if (props.modelValue) {
    return props.modelValue.replace(/-/g, '/')
  }
  return 'YYYY/MM/DD'
})

// Get min date as Date object
const minDateObj = computed(() => {
  if (props.minDate) {
    return new Date(props.minDate + 'T00:00:00')
  }
  return null
})

// Calendar data
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December']

const dayNames = [
  { short: 'Su', full: 'Sunday' },
  { short: 'Mo', full: 'Monday' },
  { short: 'Tu', full: 'Tuesday' },
  { short: 'We', full: 'Wednesday' },
  { short: 'Th', full: 'Thursday' },
  { short: 'Fr', full: 'Friday' },
  { short: 'Sa', full: 'Saturday' }
]

const currentMonthName = computed(() => {
  return `${monthNames[currentMonth.value.getMonth()]} ${currentMonth.value.getFullYear()}`
})

const calendarDays = computed(() => {
  const year = currentMonth.value.getFullYear()
  const month = currentMonth.value.getMonth()

  const firstDay = new Date(year, month, 1)
  const lastDay = new Date(year, month + 1, 0)

  const days = []

  // Add empty slots for days before the first day of month
  for (let i = 0; i < firstDay.getDay(); i++) {
    days.push({ day: '', disabled: true, date: null, isSelected: false })
  }

  // Add days of the month
  for (let d = 1; d <= lastDay.getDate(); d++) {
    const date = new Date(year, month, d)
    const dateStr = formatDate(date)
    const isDisabled = Boolean(minDateObj.value && date < minDateObj.value)
    const isSelected = props.modelValue === dateStr

    days.push({
      day: d,
      disabled: isDisabled,
      date: dateStr,
      ariaLabel: `${monthNames[month]} ${d}, ${year} (${dateStr})`,
      isSelected
    })
  }

  // Pad trailing empty slots to complete the final week row
  while (days.length % 7 !== 0) {
    days.push({ day: '', disabled: true, date: null, isSelected: false })
  }

  return days
})

const calendarWeeks = computed(() => {
  const weeks = []
  for (let i = 0; i < calendarDays.value.length; i += 7) {
    weeks.push(calendarDays.value.slice(i, i + 7))
  }
  return weeks
})

const activeTabDate = computed(() => {
  const enabledDays = calendarDays.value.filter(d => d.date && !d.disabled)
  if (enabledDays.length === 0) return ''
  if (focusedDateStr.value && enabledDays.some(d => d.date === focusedDateStr.value)) {
    return focusedDateStr.value
  }
  if (props.modelValue && enabledDays.some(d => d.date === props.modelValue)) {
    return props.modelValue
  }
  return enabledDays[0].date
})

function formatDate(date) {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
}

function focusDayButton(dateStr) {
  nextTick(() => {
    if (!pickerRef.value || !dateStr) return
    const btn = pickerRef.value.querySelector(`button[data-date="${dateStr}"]`)
    if (btn && !btn.disabled) {
      btn.focus()
    }
  })
}

function openPicker() {
  if (selectedDate.value) {
    currentMonth.value = new Date(selectedDate.value)
  } else if (minDateObj.value) {
    currentMonth.value = new Date(minDateObj.value)
  } else {
    currentMonth.value = new Date()
  }
  isOpen.value = true
  nextTick(() => {
    const target = activeTabDate.value
    if (target) {
      focusedDateStr.value = target
      focusDayButton(target)
    }
  })
}

function togglePicker() {
  if (isOpen.value) {
    closePicker(true)
  } else {
    openPicker()
  }
}

function closePicker(restoreFocus = false) {
  if (!isOpen.value) return
  isOpen.value = false
  if (restoreFocus) {
    nextTick(() => {
      triggerRef.value?.focus()
    })
  }
}

function selectDate(dateStr) {
  if (dateStr) {
    emit('update:modelValue', dateStr)
    closePicker(true)
  }
}

const canGoPrevMonth = computed(() => {
  if (!minDateObj.value) return true
  const curYear = currentMonth.value.getFullYear()
  const curMonth = currentMonth.value.getMonth()
  const minYear = minDateObj.value.getFullYear()
  const minMonth = minDateObj.value.getMonth()
  return curYear > minYear || (curYear === minYear && curMonth > minMonth)
})

function prevMonth() {
  if (!canGoPrevMonth.value) return
  const newDate = new Date(currentMonth.value)
  newDate.setDate(1)
  newDate.setMonth(newDate.getMonth() - 1)
  currentMonth.value = newDate
}

function nextMonth() {
  const newDate = new Date(currentMonth.value)
  newDate.setDate(1)
  newDate.setMonth(newDate.getMonth() + 1)
  currentMonth.value = newDate
}

function moveFocusByDays(baseDateStr, deltaDays) {
  if (!baseDateStr) return
  const target = new Date(baseDateStr + 'T00:00:00')
  target.setDate(target.getDate() + deltaDays)
  if (minDateObj.value && target < minDateObj.value) {
    return
  }
  const targetStr = formatDate(target)
  if (
    target.getFullYear() !== currentMonth.value.getFullYear() ||
    target.getMonth() !== currentMonth.value.getMonth()
  ) {
    currentMonth.value = new Date(target.getFullYear(), target.getMonth(), 1)
  }
  focusedDateStr.value = targetStr
  focusDayButton(targetStr)
}

function handleDayKeydown(event, dateStr) {
  switch (event.key) {
    case 'ArrowRight':
      event.preventDefault()
      moveFocusByDays(dateStr, 1)
      break
    case 'ArrowLeft':
      event.preventDefault()
      moveFocusByDays(dateStr, -1)
      break
    case 'ArrowDown':
      event.preventDefault()
      moveFocusByDays(dateStr, 7)
      break
    case 'ArrowUp':
      event.preventDefault()
      moveFocusByDays(dateStr, -7)
      break
    case 'PageDown':
      event.preventDefault()
      nextMonth()
      nextTick(() => {
        const target = activeTabDate.value
        if (target) {
          focusedDateStr.value = target
          focusDayButton(target)
        }
      })
      break
    case 'PageUp':
      event.preventDefault()
      if (!canGoPrevMonth.value) break
      prevMonth()
      nextTick(() => {
        const target = activeTabDate.value
        if (target) {
          focusedDateStr.value = target
          focusDayButton(target)
        }
      })
      break
    case 'Escape':
      event.preventDefault()
      event.stopPropagation()
      closePicker(true)
      break
  }
}

// Close on click outside
function handleClickOutside(event) {
  if (pickerRef.value && !pickerRef.value.contains(event.target)) {
    closePicker(false)
  }
}

// Close on Escape key
function handleKeydown(event) {
  if (event.key === 'Escape' && isOpen.value) {
    event.preventDefault()
    closePicker(true)
  }
}

onMounted(() => {
  document.addEventListener('click', handleClickOutside)
  document.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  document.removeEventListener('click', handleClickOutside)
  document.removeEventListener('keydown', handleKeydown)
})
</script>

<template>
  <div class="date-picker" ref="pickerRef">
    <button
      ref="triggerRef"
      type="button"
      class="date-input"
      :id="id"
      :aria-labelledby="computedLabelledby"
      :aria-describedby="ariaDescribedby"
      aria-haspopup="dialog"
      :aria-expanded="String(isOpen)"
      :aria-controls="dialogId"
      @click="togglePicker"
      data-testid="datepicker-input"
    >
      <span :id="valueId" :class="{ placeholder: !modelValue }">{{ displayDate }}</span>
      <svg
        class="calendar-icon"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        stroke-width="2"
        aria-hidden="true"
        focusable="false"
      >
        <rect x="3" y="4" width="18" height="18" rx="2" ry="2"></rect>
        <line x1="16" y1="2" x2="16" y2="6"></line>
        <line x1="8" y1="2" x2="8" y2="6"></line>
        <line x1="3" y1="10" x2="21" y2="10"></line>
      </svg>
    </button>

    <div
      v-if="isOpen"
      :id="dialogId"
      class="calendar-dropdown"
      role="dialog"
      aria-label="Choose expiry date"
      data-testid="datepicker-calendar"
    >
      <div class="calendar-header">
        <button
          type="button"
          class="nav-btn"
          aria-label="Previous month"
          :disabled="!canGoPrevMonth"
          @click="prevMonth"
          data-testid="datepicker-prev"
        >&lt;</button>
        <span
          class="month-label"
          aria-live="polite"
          data-testid="datepicker-month-label"
        >{{ currentMonthName }}</span>
        <button
          type="button"
          class="nav-btn"
          aria-label="Next month"
          @click="nextMonth"
          data-testid="datepicker-next"
        >&gt;</button>
      </div>

      <div class="calendar-grid" role="grid" :aria-label="currentMonthName">
        <div class="calendar-row" role="row">
          <div
            v-for="day in dayNames"
            :key="day.short"
            class="day-header"
            role="columnheader"
            :aria-label="day.full"
          >{{ day.short }}</div>
        </div>
        <div
          v-for="(week, weekIndex) in calendarWeeks"
          :key="weekIndex"
          class="calendar-row"
          role="row"
        >
          <div
            v-for="(item, dayIndex) in week"
            :key="`${weekIndex}-${dayIndex}`"
            class="day-cell-wrapper"
            role="gridcell"
            :aria-selected="item.date ? String(item.isSelected) : undefined"
          >
            <button
              v-if="item.date"
              type="button"
              class="day-cell"
              :class="{
                disabled: item.disabled,
                selected: item.isSelected
              }"
              :disabled="item.disabled"
              :aria-label="item.ariaLabel"
              :aria-pressed="String(item.isSelected)"
              :tabindex="item.date === activeTabDate ? 0 : -1"
              :data-date="item.date"
              :data-testid="`datepicker-day-${item.date}`"
              @click="!item.disabled && selectDate(item.date)"
              @keydown="handleDayKeydown($event, item.date)"
              @focus="focusedDateStr = item.date"
            >
              {{ item.day }}
            </button>
            <span v-else class="day-cell empty" aria-hidden="true"></span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.date-picker {
  position: relative;
  width: 200px;
}

.date-input {
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  border: 2px solid #ddd;
  border-radius: var(--input-radius, 4px);
  background-color: white;
  cursor: pointer;
  font-family: inherit;
  font-size: var(--font-size-normal, 14px);
  color: inherit;
  text-align: left;
}

.date-input:hover {
  border-color: #bbb;
}

.date-input:focus-visible {
  outline: 2px solid var(--color-primary, #3290FF);
  outline-offset: 2px;
  border-color: var(--color-primary, #3290FF);
}

.date-input .placeholder {
  color: #666;
}

.calendar-icon {
  width: 18px;
  height: 18px;
  color: #666;
  flex-shrink: 0;
}

.calendar-dropdown {
  position: absolute;
  top: 100%;
  left: 0;
  margin-top: 4px;
  background: white;
  border: 1px solid #ddd;
  border-radius: 8px;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
  padding: 12px;
  z-index: 1000;
  width: 280px;
}

.calendar-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 12px;
}

.nav-btn {
  background: none;
  border: 1px solid #ddd;
  border-radius: 4px;
  padding: 4px 10px;
  cursor: pointer;
  font-size: 14px;
  color: var(--color-text, #213547);
}

.nav-btn:hover:not(:disabled) {
  background-color: #f5f5f5;
}

.nav-btn:disabled {
  color: #ccc;
  cursor: not-allowed;
}

.nav-btn:focus-visible {
  outline: 2px solid var(--color-primary, #136FD9);
  outline-offset: 1px;
}

.month-label {
  font-weight: 500;
  font-size: 14px;
}

.calendar-grid {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.calendar-row {
  display: grid;
  grid-template-columns: repeat(7, 1fr);
  gap: 2px;
}

.day-header {
  text-align: center;
  font-size: 12px;
  font-weight: 500;
  color: #555;
  padding: 8px 0;
}

.day-cell-wrapper {
  display: flex;
}

.day-cell {
  width: 100%;
  background: none;
  border: none;
  text-align: center;
  padding: 8px 0;
  cursor: pointer;
  border-radius: 4px;
  font-family: inherit;
  font-size: 14px;
  color: var(--color-text, #213547);
}

.day-cell:hover:not(:disabled):not(.empty) {
  background-color: #e3f2fd;
}

.day-cell:focus-visible {
  position: relative;
  z-index: 1;
  outline: 2px solid var(--color-primary, #136FD9);
  outline-offset: 1px;
}

.day-cell.selected {
  background-color: var(--color-primary, #136FD9);
  color: white;
}

.day-cell.selected:focus-visible {
  outline: 2px solid var(--color-text, #213547);
  outline-offset: 2px;
}

.day-cell.disabled,
.day-cell:disabled {
  color: #ccc;
  cursor: not-allowed;
}

.day-cell.empty {
  display: block;
  cursor: default;
}
</style>
