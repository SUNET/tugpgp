import { createRouter, createWebHistory } from 'vue-router'

import StartView from '../views/StartView.vue'
import UserDetailsView from '../views/UserDetailsView.vue'
import GeneratingView from '../views/GeneratingView.vue'
import YubikeyView from '../views/YubikeyView.vue'
import UploadingView from '../views/UploadingView.vue'
import UploadSuccessView from '../views/UploadSuccessView.vue'
import SaveDirView from '../views/SaveDirView.vue'
import PinsView from '../views/PinsView.vue'
import FinalView from '../views/FinalView.vue'
import ErrorView from '../views/ErrorView.vue'
import UpdateExpiryView from '../views/UpdateExpiryView.vue'
import ExpiryPinView from '../views/ExpiryPinView.vue'
import UpdateSuccessView from '../views/UpdateSuccessView.vue'

const routes = [
  {
    path: '/',
    name: 'start',
    component: StartView,
    meta: { title: 'Tugpgp - Welcome' }
  },
  {
    path: '/user-details',
    name: 'user-details',
    component: UserDetailsView,
    meta: { title: 'Tugpgp - User Details' }
  },
  {
    path: '/generating',
    name: 'generating',
    component: GeneratingView,
    meta: { title: 'Tugpgp - Generating Keys' }
  },
  {
    path: '/yubikey',
    name: 'yubikey',
    component: YubikeyView,
    meta: { title: 'Tugpgp - Connect Yubikey' }
  },
  {
    path: '/uploading',
    name: 'uploading',
    component: UploadingView,
    meta: { title: 'Tugpgp - Uploading to Yubikey' }
  },
  {
    path: '/upload-success',
    name: 'upload-success',
    component: UploadSuccessView,
    meta: { title: 'Tugpgp - Upload Successful' }
  },
  {
    path: '/save-public',
    name: 'save-public',
    component: SaveDirView,
    props: { keyType: 'public' },
    meta: { title: 'Tugpgp - Save Public Key' }
  },
  {
    path: '/save-secret',
    name: 'save-secret',
    component: SaveDirView,
    props: { keyType: 'secret' },
    meta: { title: 'Tugpgp - Save Secret Key' }
  },
  {
    path: '/pins/user',
    name: 'pins-user',
    component: PinsView,
    props: { pinType: 'user' },
    meta: { title: 'Tugpgp - Set User PIN' }
  },
  {
    path: '/pins/admin',
    name: 'pins-admin',
    component: PinsView,
    props: { pinType: 'admin' },
    meta: { title: 'Tugpgp - Set Admin PIN' }
  },
  {
    path: '/final',
    name: 'final',
    component: FinalView,
    meta: { title: 'Tugpgp - Yubikey Ready' }
  },
  {
    path: '/error',
    name: 'error',
    component: ErrorView,
    meta: { title: 'Tugpgp - Error' }
  },
  {
    path: '/update-expiry',
    name: 'update-expiry',
    component: UpdateExpiryView,
    meta: { title: 'Tugpgp - Update Key Expiry' }
  },
  {
    path: '/expiry-pin',
    name: 'expiry-pin',
    component: ExpiryPinView,
    meta: { title: 'Tugpgp - Confirm Expiry Update' }
  },
  {
    path: '/update-success',
    name: 'update-success',
    component: UpdateSuccessView,
    meta: { title: 'Tugpgp - Expiry Updated' }
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

router.afterEach((to) => {
  document.title = to.meta?.title || 'Tugpgp'
})

export default router
