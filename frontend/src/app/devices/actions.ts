'use server'

import { createClient } from '@/utils/supabase/server'
import { revalidatePath } from 'next/cache'
import { customAlphabet } from 'nanoid'

// Generate a user-friendly, 6-character uppercase alphanumeric pairing code
const generatePairingCode = customAlphabet('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ', 6)

export async function addDevice(formData: FormData) {
  const supabase = createClient()

  const { data: { user } } = await supabase.auth.getUser()
  if (!user) {
    return { error: 'You must be logged in to add a device.' }
  }

  // Get user's organization ID from their profile
  const { data: profile, error: profileError } = await supabase
    .from('profiles')
    .select('organization_id')
    .eq('id', user.id)
    .single()

  if (profileError || !profile) {
    return { error: 'Could not find your organization.' }
  }

  const deviceName = formData.get('deviceName') as string
  if (!deviceName || deviceName.trim().length === 0) {
    return { error: 'Device name cannot be empty.' }
  }

  const newDevice = {
    name: deviceName,
    organization_id: profile.organization_id,
    pairing_code: generatePairingCode(),
    status: 'unpaired' as const,
  }

  const { error } = await supabase.from('devices').insert(newDevice)

  if (error) {
    console.error('Error adding device:', error)
    // Could be a duplicate pairing code, though highly unlikely.
    // Or a database policy violation.
    return { error: 'Failed to add the device to the database.' }
  }

  // Invalidate the cache for the devices page to show the new device
  revalidatePath('/devices')

  return { success: true }
}