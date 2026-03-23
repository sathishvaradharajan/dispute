import React, { useEffect, useState } from 'react'
import { healthDb } from '../api'
import { Database, RefreshCw, CheckCircle, XCircle } from 'lucide-react'

export default function DbHealth() {
  const [health, setHealth] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  const load = async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await healthDb()
      setHealth(res.data)
    } catch (err) {
      if (err.response?.data) {
        setHealth(err.response.data)
      } else {
        setError(err.message)
      }
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { load() }, [])

  const isUp = health?.status === 'UP'

  return (
    <div className="max-w-2xl mx-auto">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-2xl font-bold text-gray-900">Database Health</h2>
        <button onClick={load} className="flex items-center gap-2 px-3 py-2 text-sm bg-white border rounded-lg hover:bg-gray-50">
          <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} /> Refresh
        </button>
      </div>

      {error && (
        <div className="mb-4 p-4 bg-red-50 border border-red-200 rounded-lg text-red-800">
          Connection error: {error}
        </div>
      )}

      {health && (
        <div className="bg-white rounded-lg shadow-sm border border-gray-200 overflow-hidden">
          {/* Status Banner */}
          <div className={`p-6 ${isUp ? 'bg-green-50' : 'bg-red-50'}`}>
            <div className="flex items-center gap-3">
              {isUp ? (
                <CheckCircle className="h-10 w-10 text-green-600" />
              ) : (
                <XCircle className="h-10 w-10 text-red-600" />
              )}
              <div>
                <h3 className={`text-2xl font-bold ${isUp ? 'text-green-800' : 'text-red-800'}`}>
                  {health.status}
                </h3>
                <p className="text-sm text-gray-600">
                  Database: {health.database || 'N/A'}
                </p>
              </div>
            </div>
          </div>

          {/* Table Counts */}
          {health.tables && (
            <div className="p-6">
              <h4 className="text-lg font-semibold text-gray-900 mb-4 flex items-center gap-2">
                <Database className="h-5 w-5 text-indigo-600" /> Table Record Counts
              </h4>
              <div className="grid grid-cols-2 md:grid-cols-3 gap-4">
                {Object.entries(health.tables).map(([table, count]) => (
                  <div key={table} className="bg-gray-50 rounded-lg p-4 border">
                    <p className="text-xs font-medium text-gray-500 uppercase">{table}</p>
                    <p className="text-2xl font-bold text-gray-900 mt-1">{count}</p>
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* Error Details */}
          {health.error && (
            <div className="p-6 border-t border-gray-200">
              <h4 className="text-sm font-semibold text-red-700 mb-2">Error Details</h4>
              <pre className="text-xs text-red-600 bg-red-50 p-3 rounded-lg overflow-x-auto">
                {health.error}
              </pre>
            </div>
          )}
        </div>
      )}
    </div>
  )
}
