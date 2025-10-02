import { createClient } from '@/utils/supabase/server'
import { redirect } from 'next/navigation'
import DashboardLayout from '@/components/DashboardLayout'

export default async function HomePage() {
  const supabase = createClient()

  const { data: { user } } = await supabase.auth.getUser()
  if (!user) {
    redirect('/login')
  }

  return (
    <DashboardLayout userEmail={user.email || 'No email'}>
      <h1 className="text-3xl font-bold">Welcome to Panasonic SignEdge</h1>
      <p className="mt-4 text-gray-700">
        This is your central hub for managing digital signage content.
      </p>
      <div className="mt-8 grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <div className="bg-white p-6 rounded-lg shadow-md">
          <h2 className="text-xl font-semibold mb-2">Manage Devices</h2>
          <p className="text-gray-600">Add new screens, monitor their status, and deploy content from one place.</p>
        </div>
        <div className="bg-white p-6 rounded-lg shadow-md">
          <h2 className="text-xl font-semibold mb-2">Create Playlists</h2>
          <p className="text-gray-600">Organize your images, videos, and web content into seamless playlists.</p>
        </div>
        <div className="bg-white p-6 rounded-lg shadow-md">
          <h2 className="text-xl font-semibold mb-2">Schedule Content</h2>
          <p className="text-gray-600">Define when and where your content should be displayed with advanced scheduling.</p>
        </div>
      </div>
    </DashboardLayout>
  )
}