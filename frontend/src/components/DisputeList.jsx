import React, { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { searchDisputes } from '../api'
import { Search, RefreshCw } from 'lucide-react'

const statusColors = {
  CREATED: 'bg-blue-100 text-blue-800',
  PENDING_REVIEW: 'bg-yellow-100 text-yellow-800',
  APPROVED: 'bg-green-100 text-green-800',
  REJECTED: 'bg-red-100 text-red-800',
  REFUND_INITIATED: 'bg-purple-100 text-purple-800',
  REFUNDED: 'bg-emerald-100 text-emerald-800',
}

export default function DisputeList() {
  const [disputes, setDisputes] = useState([])
  const [loading, setLoading] = useState(false)
  const [filterCust, setFilterCust] = useState('')
  const [filterStatus, setFilterStatus] = useState('')

  const loadDisputes = async () => {
    setLoading(true)
    try {
      const params = {}
      if (filterCust) params.custId = filterCust
      if (filterStatus) params.status = filterStatus
      const res = await searchDisputes(params)
      setDisputes(res.data.disputes || [])
    } catch (err) {
      console.error('Error loading disputes:', err)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    loadDisputes()
  }, [])

  const handleSearch = (e) => {
    e.preventDefault()
    loadDisputes()
  }

  return (
    <div>
      <h2 className="text-2xl font-bold text-gray-900 mb-6">Dispute List</h2>

      {/* Filters */}
      <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-4 mb-6">
        <form onSubmit={handleSearch} className="flex flex-wrap items-end gap-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Customer ID</label>
            <input type="number" value={filterCust} onChange={(e) => setFilterCust(e.target.value)}
              placeholder="All" className="border border-gray-300 rounded-lg px-3 py-2 w-32 focus:ring-2 focus:ring-indigo-500" />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Status</label>
            <select value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)}
              className="border border-gray-300 rounded-lg px-3 py-2 w-48 focus:ring-2 focus:ring-indigo-500">
              <option value="">All Statuses</option>
              <option value="CREATED">Created</option>
              <option value="PENDING_REVIEW">Pending Review</option>
              <option value="APPROVED">Approved</option>
              <option value="REJECTED">Rejected</option>
              <option value="REFUND_INITIATED">Refund Initiated</option>
              <option value="REFUNDED">Refunded</option>
            </select>
          </div>
          <button type="submit" className="flex items-center gap-2 bg-indigo-600 text-white px-4 py-2 rounded-lg font-medium hover:bg-indigo-700 transition-colors">
            <Search className="h-4 w-4" /> Search
          </button>
          <button type="button" onClick={() => { setFilterCust(''); setFilterStatus(''); }}
            className="flex items-center gap-2 border border-gray-300 px-4 py-2 rounded-lg font-medium hover:bg-gray-50 transition-colors">
            <RefreshCw className="h-4 w-4" /> Reset
          </button>
        </form>
      </div>

      {/* Table */}
      <div className="bg-white rounded-lg shadow-sm border border-gray-200 overflow-hidden">
        {loading ? (
          <div className="flex items-center justify-center h-32">
            <RefreshCw className="h-6 w-6 animate-spin text-indigo-600" />
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full divide-y divide-gray-200">
              <thead className="bg-gray-50">
                <tr>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">ID</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Customer</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Txn ID</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Amount</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Status</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Created</th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {disputes.length === 0 ? (
                  <tr><td colSpan={7} className="px-6 py-8 text-center text-gray-500">No disputes found</td></tr>
                ) : (
                  disputes.map((d) => (
                    <tr key={d.disputeId} className="hover:bg-gray-50">
                      <td className="px-6 py-4">
                        <Link to={`/disputes/${d.disputeId}`} className="text-indigo-600 font-medium hover:underline">
                          #{d.disputeId}
                        </Link>
                      </td>
                      <td className="px-6 py-4 text-sm text-gray-700">{d.custId}</td>
                      <td className="px-6 py-4 text-sm text-gray-700">{d.txnId}</td>
                      <td className="px-6 py-4 text-sm text-gray-700">{d.disputeType?.replaceAll('_', ' ')}</td>
                      <td className="px-6 py-4 text-sm font-medium text-gray-900">&#8377;{d.claimAmount?.toLocaleString()}</td>
                      <td className="px-6 py-4">
                        <span className={`px-2 py-1 rounded-full text-xs font-medium ${statusColors[d.status] || 'bg-gray-100'}`}>
                          {d.status?.replaceAll('_', ' ')}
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
        )}
        <div className="px-6 py-3 bg-gray-50 border-t border-gray-200 text-sm text-gray-500">
          {disputes.length} dispute(s) found
        </div>
      </div>
    </div>
  )
}
