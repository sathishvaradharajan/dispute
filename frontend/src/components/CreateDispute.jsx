import React, { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { createDispute, getCustomers, getTransactions } from '../api'
import { PlusCircle, AlertTriangle, CheckCircle } from 'lucide-react'

export default function CreateDispute() {
  const navigate = useNavigate()
  const [customers, setCustomers] = useState([])
  const [transactions, setTransactions] = useState([])
  const [form, setForm] = useState({
    custId: '',
    txnId: '',
    disputeType: '',
    claimAmount: '',
    actor: 'CUSTOMER',
  })
  const [result, setResult] = useState(null)
  const [error, setError] = useState(null)
  const [submitting, setSubmitting] = useState(false)

  useEffect(() => {
    getCustomers().then((res) => setCustomers(res.data.customers || []))
  }, [])

  useEffect(() => {
    if (form.custId) {
      getTransactions(form.custId).then((res) => setTransactions(res.data.transactions || []))
    } else {
      setTransactions([])
    }
  }, [form.custId])

  const handleChange = (e) => {
    setForm({ ...form, [e.target.name]: e.target.value })
    setError(null)
    setResult(null)
  }

  const handleSubmit = async (e) => {
    e.preventDefault()
    setSubmitting(true)
    setError(null)
    setResult(null)
    try {
      const res = await createDispute({
        txnId: parseInt(form.txnId),
        custId: parseInt(form.custId),
        disputeType: form.disputeType,
        claimAmount: parseFloat(form.claimAmount),
        actor: form.actor,
      })
      setResult(res.data)
    } catch (err) {
      const msg = err.response?.data?.error || err.message
      setError(msg)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="max-w-2xl mx-auto">
      <h2 className="text-2xl font-bold text-gray-900 mb-6">Create Dispute</h2>

      <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <form onSubmit={handleSubmit} className="space-y-5">
          {/* Customer */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Customer</label>
            <select name="custId" value={form.custId} onChange={handleChange} required
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500">
              <option value="">Select Customer...</option>
              {customers.map((c) => (
                <option key={c.custId} value={c.custId}>
                  {c.custId} - {c.name} (KYC: {c.kycStatus})
                </option>
              ))}
            </select>
          </div>

          {/* Transaction */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Transaction</label>
            <select name="txnId" value={form.txnId} onChange={handleChange} required
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500">
              <option value="">Select Transaction...</option>
              {transactions.map((t) => (
                <option key={t.txnId} value={t.txnId}>
                  #{t.txnId} - &#8377;{t.amount} @ {t.merchant} ({t.status})
                </option>
              ))}
            </select>
          </div>

          {/* Dispute Type */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Dispute Type</label>
            <select name="disputeType" value={form.disputeType} onChange={handleChange} required
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500">
              <option value="">Select Type...</option>
              <option value="DUPLICATE_CHARGE">Duplicate Charge (30-day window)</option>
              <option value="SERVICE_NOT_DELIVERED">Service Not Delivered (15-day window)</option>
              <option value="WRONG_AMOUNT">Wrong Amount (7-day window)</option>
              <option value="FRAUD_SUSPECTED">Fraud Suspected (60-day window, manual review)</option>
            </select>
          </div>

          {/* Claim Amount */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Claim Amount (INR)</label>
            <input type="number" name="claimAmount" value={form.claimAmount} onChange={handleChange}
              step="0.01" min="0.01" required
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500" />
          </div>

          {/* Actor */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Actor</label>
            <input type="text" name="actor" value={form.actor} onChange={handleChange}
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500" />
          </div>

          <button type="submit" disabled={submitting}
            className="w-full flex items-center justify-center gap-2 bg-indigo-600 text-white px-4 py-2.5 rounded-lg font-medium hover:bg-indigo-700 disabled:opacity-50 transition-colors">
            <PlusCircle className="h-5 w-5" />
            {submitting ? 'Submitting...' : 'Submit Dispute'}
          </button>
        </form>

        {/* Result */}
        {result && (
          <div className="mt-6 p-4 bg-green-50 border border-green-200 rounded-lg">
            <div className="flex items-center gap-2 text-green-800 font-semibold mb-2">
              <CheckCircle className="h-5 w-5" /> Dispute Created
            </div>
            <p className="text-sm text-green-700">{result.message}</p>
            {result.dispute && (
              <button onClick={() => navigate(`/disputes/${result.dispute.disputeId}`)}
                className="mt-3 text-sm text-indigo-600 hover:underline font-medium">
                View Dispute #{result.dispute.disputeId} &rarr;
              </button>
            )}
          </div>
        )}

        {/* Error */}
        {error && (
          <div className="mt-6 p-4 bg-red-50 border border-red-200 rounded-lg">
            <div className="flex items-center gap-2 text-red-800 font-semibold mb-1">
              <AlertTriangle className="h-5 w-5" /> Error
            </div>
            <p className="text-sm text-red-700">{error}</p>
          </div>
        )}
      </div>
    </div>
  )
}
