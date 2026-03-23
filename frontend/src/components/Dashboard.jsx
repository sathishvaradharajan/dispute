import React, { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { searchDisputes, healthDb } from '../api'
import { AlertCircle, CheckCircle, Clock, XCircle, RefreshCw } from 'lucide-react'

const statusColors = {
  CREATED: 'bg-blue-100 text-blue-800',
  PENDING_REVIEW: 'bg-yellow-100 text-yellow-800',
  APPROVED: 'bg-green-100 text-green-800',
  REJECTED: 'bg-red-100 text-red-800',
  REFUND_INITIATED: 'bg-purple-100 text-purple-800',
  REFUNDED: 'bg-emerald-100 text-emerald-800',
}

export default function Dashboard() {
  const [disputes, setDisputes] = useState([])
  const [dbStatus, setDbStatus] = useState(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    loadData()
  }, [])

  const loadData = async () => {
    setLoading(true)
    try {
      const [dRes, hRes] = await Promise.all([searchDisputes({}), healthDb()])
      setDisputes(dRes.data.disputes || [])
      setDbStatus(hRes.data)
    } catch (err) {
      console.error('Dashboard load error:', err)
    } finally {
      setLoading(false)
    }
  }

  const countByStatus = (s) => disputes.filter((d) => d.status === s).length

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="h-8 w-8 animate-spin text-indigo-600" />
      </div>
    )
  }

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-2xl font-bold text-gray-900">Dashboard</h2>
        <button onClick={loadData} className="flex items-center gap-2 px-3 py-2 text-sm bg-white border rounded-lg hover:bg-gray-50">
          <RefreshCw className="h-4 w-4" /> Refresh
        </button>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
        <StatCard icon={<AlertCircle className="h-6 w-6 text-blue-600" />} label="Total Disputes" value={disputes.length} color="bg-blue-50" />
        <StatCard icon={<Clock className="h-6 w-6 text-yellow-600" />} label="Pending Review" value={countByStatus('PENDING_REVIEW') + countByStatus('CREATED')} color="bg-yellow-50" />
        <StatCard icon={<CheckCircle className="h-6 w-6 text-green-600" />} label="Approved" value={countByStatus('APPROVED')} color="bg-green-50" />
        <StatCard icon={<XCircle className="h-6 w-6 text-red-600" />} label="Rejected" value={countByStatus('REJECTED')} color="bg-red-50" />
      </div>

      {/* DB Status */}
      {dbStatus && (
        <div className={`mb-6 p-4 rounded-lg border ${dbStatus.status === 'UP' ? 'bg-green-50 border-green-200' : 'bg-red-50 border-red-200'}`}>
          <span className="font-semibold">Database: </span>
          <span className={dbStatus.status === 'UP' ? 'text-green-700' : 'text-red-700'}>
            {dbStatus.status} ({dbStatus.database || 'N/A'})
          </span>
        </div>
      )}

      {/* Recent Disputes */}
      <div className="bg-white rounded-lg shadow-sm border border-gray-200">
        <div className="px-6 py-4 border-b border-gray-200">
          <h3 className="text-lg font-semibold text-gray-900">Recent Disputes</h3>
        </div>
        <div className="overflow-x-auto">
          <table className="min-w-full divide-y divide-gray-200">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">ID</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Customer</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Amount</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Status</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Created</th>
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-gray-200">
              {disputes.length === 0 ? (
                <tr><td colSpan={6} className="px-6 py-8 text-center text-gray-500">No disputes found</td></tr>
              ) : (
                disputes.slice(0, 10).map((d) => (
                  <tr key={d.disputeId} className="hover:bg-gray-50 cursor-pointer">
                    <td className="px-6 py-4">
                      <Link to={`/disputes/${d.disputeId}`} className="text-indigo-600 font-medium hover:underline">
                        #{d.disputeId}
                      </Link>
                    </td>
                    <td className="px-6 py-4 text-sm text-gray-700">{d.custId}</td>
                    <td className="px-6 py-4 text-sm text-gray-700">{d.disputeType?.replace(/_/g, ' ')}</td>
                    <td className="px-6 py-4 text-sm font-medium text-gray-900">&#8377;{d.claimAmount?.toLocaleString()}</td>
                    <td className="px-6 py-4">
                      <span className={`px-2 py-1 rounded-full text-xs font-medium ${statusColors[d.status] || 'bg-gray-100 text-gray-800'}`}>
                        {d.status?.replace(/_/g, ' ')}
                      </span>
                    </td>
                    <td className="px-6 py-4 text-sm text-gray-500">
                      {d.createdAt ? new Date(d.createdAt).toLocaleDateString() : '-'}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}

function StatCard({ icon, label, value, color }) {
  return (
    <div className={`${color} rounded-lg p-5 border`}>
      <div className="flex items-center justify-between">
        <div>
          <p className="text-sm font-medium text-gray-600">{label}</p>
          <p className="text-3xl font-bold text-gray-900 mt-1">{value}</p>
        </div>
        {icon}
      </div>
    </div>
  )
}
