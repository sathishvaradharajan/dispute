import React from 'react'
import { Routes, Route, NavLink } from 'react-router-dom'
import { Shield } from 'lucide-react'
import Dashboard from './components/Dashboard'
import CreateDispute from './components/CreateDispute'
import DisputeList from './components/DisputeList'
import DisputeDetail from './components/DisputeDetail'
import DbHealth from './components/DbHealth'

export default function App() {
  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white border-b border-gray-200 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex items-center justify-between h-16">
            <div className="flex items-center gap-2">
              <Shield className="h-7 w-7 text-indigo-600" />
              <span className="text-xl font-bold text-gray-900">Dispute Orchestrator</span>
            </div>
            <nav className="flex gap-1">
              {[
                { to: '/', label: 'Dashboard' },
                { to: '/create', label: 'Create Dispute' },
                { to: '/disputes', label: 'Dispute List' },
                { to: '/health', label: 'DB Health' },
              ].map((link) => (
                <NavLink
                  key={link.to}
                  to={link.to}
                  end={link.to === '/'}
                  className={({ isActive }) =>
                    `px-4 py-2 rounded-lg text-sm font-medium transition-colors ${
                      isActive
                        ? 'bg-indigo-600 text-white'
                        : 'text-gray-600 hover:bg-gray-100 hover:text-gray-900'
                    }`
                  }
                >
                  {link.label}
                </NavLink>
              ))}
            </nav>
          </div>
        </div>
      </header>

      {/* Main Content */}
      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <Routes>
          <Route path="/" element={<Dashboard />} />
          <Route path="/create" element={<CreateDispute />} />
          <Route path="/disputes" element={<DisputeList />} />
          <Route path="/disputes/:id" element={<DisputeDetail />} />
          <Route path="/health" element={<DbHealth />} />
        </Routes>
      </main>
    </div>
  )
}
