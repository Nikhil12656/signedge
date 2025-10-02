'use client'

import { useFormState, useFormStatus } from 'react-dom'
import { addDevice } from './actions'
import { useEffect, useRef } from 'react'

const initialState = {
  error: '',
}

function SubmitButton() {
  const { pending } = useFormStatus()

  return (
    <button
      type="submit"
      aria-disabled={pending}
      disabled={pending}
      className="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 disabled:bg-gray-400"
    >
      {pending ? 'Adding...' : 'Add Device'}
    </button>
  )
}

export default function AddDeviceForm() {
  const [state, formAction] = useFormState(addDevice, initialState)
  const formRef = useRef<HTMLFormElement>(null)

  useEffect(() => {
    // Reset the form after successful submission
    if (state?.success) {
      formRef.current?.reset()
    }
  }, [state])

  return (
    <form ref={formRef} action={formAction} className="p-6 mb-8 bg-white shadow-md rounded-lg">
      <h2 className="text-xl font-semibold mb-4">Add New Device</h2>
      <div className="flex items-center space-x-4">
        <div className="flex-grow">
          <label htmlFor="deviceName" className="sr-only">Device Name</label>
          <input
            id="deviceName"
            name="deviceName"
            type="text"
            placeholder="e.g., Lobby Display"
            required
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <SubmitButton />
      </div>
      {state?.error && <p className="mt-2 text-sm text-red-600">{state.error}</p>}
      {state?.success && <p className="mt-2 text-sm text-green-600">Device added successfully!</p>}
    </form>
  )
}