import { ReactNode } from 'react';
import { createClient } from '@/utils/supabase/server';
import { redirect } from 'next/navigation';

async function signOut() {
  'use server'
  const supabase = createClient()
  await supabase.auth.signOut()
  return redirect('/login')
}

export default function DashboardLayout({ children, userEmail }: { children: ReactNode, userEmail: string }) {
  return (
    <div className="flex h-screen bg-gray-100">
      <aside className="w-64 bg-gray-800 text-white p-5 flex flex-col">
        <h1 className="text-2xl font-bold mb-10">SignEdge</h1>
        <nav className="flex-1">
          <a href="/" className="block py-2.5 px-4 rounded transition duration-200 hover:bg-gray-700">Dashboard</a>
          <a href="/devices" className="block py-2.5 px-4 rounded transition duration-200 hover:bg-gray-700 bg-gray-700">Devices</a>
          <a href="/playlists" className="block py-2.5 px-4 rounded transition duration-200 hover:bg-gray-700">Playlists</a>
          <a href="/assets" className="block py-2.5 px-4 rounded transition duration-200 hover:bg-gray-700">Assets</a>
        </nav>
        <div className="mt-auto">
          <span className="text-sm text-gray-400 block mb-2">v0.1.0</span>
        </div>
      </aside>
      <div className="flex-1 flex flex-col">
        <header className="flex justify-end items-center p-4 bg-white border-b">
          <div className="flex items-center">
            <span className="mr-4 text-sm">{userEmail}</span>
            <form action={signOut}>
              <button className="px-4 py-2 bg-gray-200 text-sm font-medium rounded hover:bg-gray-300">
                Sign Out
              </button>
            </form>
          </div>
        </header>
        <main className="flex-1 p-10 overflow-y-auto">
          {children}
        </main>
      </div>
    </div>
  );
}