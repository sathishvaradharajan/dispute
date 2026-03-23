import React, { useEffect, useState } from 'react'
import { useParams, Link } from 'react-router-dom'
import { getDispute, decideDispute, issueRefund } from '../api'
import { ArrowLeft, CheckCircle, XCircle, Eye, CreditCard, RefreshCw, AlertTriangle } from 'lucide-react'

const statusColors = {
  CREATED: 'bg-blue-100 text-blue-800',
  PENDING_REVIEW: 'bg-yellow-100 text-yellow-800',
  APPROVED: 'bg-green-100 text-green-800',
  REJECTED: 'bg-red-100 text-red-800',
  REFUND_INITIATED: 'bg-purple-100 text-purple-800',
  REFUNDED: 'bg-emerald-100 text-emerald-800',
}

export default function DisputeDetail() {
  const { id } = useParams()
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [actionMsg, setActionMsg] = useState(null)
  const [actionErr, setActionErr] = useState(null)
  const [acting, setActing] = useState(false)

  const load = async () => {
    setLoading(true)
    try {
      const res = await getDispute(id)
      setData(res.data)
    } catch (err) {
      console.error('Error:', err)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { load() }, [id])

  const handleDecision = async (decision) => {
    setActing(true)
    setActionMsg(null)
    setActionErr(null)
    try {
      const res = await decideDispute(id, { decision, actor: 'AGENT' })
      setActionMsg(res.data.message || `Decision ${decision} applied`)
      load()
    } catch (err) {
      setActionErr(err.response?.data?.error || err.message)
    } finally {
      setActing(false)
    }
  }

  const handleRefund = async () => {
    setActing(true)
    setActionMsg(null)
    setActionErr(null)
    try {
      const res = await issueRefund(id, { actor: 'AGENT' })
      setActionMsg(res.data.message || 'Refund issued')
      load()
    } catch (err) {
      setActionErr(err.response?.data?.error || err.message)
    } finally {
      setActing(false)
    }
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="h-8 w-8 animate-spin text-indigo-600" />
      </div>
    )
  }

  if (!data || !data.dispute) {
    return <div className="text-center py-12 text-gray-500">Dispute not found</div>
  }

  const dispute = data.dispute
  const txn = data.transaction
  const events = data.events || []
  const refunds = data.refunds || []
  const canDecide = ['CREATED', 'PENDING_REVIEW'].includes(dispute.status)
  const canRefund = dispute.status === 'APPROVED'

  return (
    <div>
      <Link to="/disputes" className="inline-flex items-center gap-1 text-sm text-indigo-600 hover:underline mb-4">
        <ArrowLeft className="h-4 w-4" /> Back to List
      </Link>

      <div className="flex items-center justify-between mb-6">
        <h2 className="text-2xl font-bold text-gray-900">Dispute #{dispute.disputeId}</h2>
        <span className={`px-3 py-1 rounded-full text-sm font-medium ${statusColors[dispute.status] || 'bg-gray-100'}`}>
          {dispute.status?.replaceAll('_', ' ')}
        </span>
      </div>

      {/* Action Messages */}
      {actionMsg && (
        <div className="mb-4 p-3 bg-green-50 border border-green-200 rounded-lg text-sm text-green-800 flex items-center gap-2">
          <CheckCircle className="h-4 w-4" /> {actionMsg}
        </div>
      )}
      {actionErr && (
        <div className="mb-4 p-3 bg-red-50 border border-red-200 rounded-lg text-sm text-red-800 flex items-center gap-2">
          <AlertTriangle className="h-4 w-4" /> {actionErr}
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Dispute Info */}
        <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
          <h3 className="text-lg font-semibold mb-4">Dispute Info</h3>
          <dl className="space-y-3">
            <Row label="Type" value={dispute.disputeType?.replaceAll('_', ' ')} />
            <Row label="Claim Amount" value={`₹${dispute.claimAmount?.toLocaleString()}`} />
            <Row label="Customer ID" value={dispute.custId} />
            <Row label="Transaction ID" value={dispute.txnId} />
            <Row label="Created" value={dispute.createdAt ? new Date(dispute.createdAt).toLocaleString() : '-'} />
            <Row label="Updated" value={dispute.updatedAt ? new Date(dispute.updatedAt).toLocaleString() : '-'} />
          </dl>
        </div>

        {/* Transaction Info */}
        {txn && (
          <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
            <h3 className="text-lg font-semibold mb-4">Transaction Info</h3>
            <dl className="space-y-3">
              <Row label="Txn ID" value={txn.txnId} />
              <Row label="Amount" value={`₹${txn.amount?.toLocaleString()}`} />
              <Row label="Merchant" value={txn.merchant} />
              <Row label="Status" value={txn.status} />
              <Row label="Currency" value={txn.currency} />
              <Row label="Txn Date" value={txn.txnTs ? new Date(txn.txnTs).toLocaleString() : '-'} />
            </dl>
          </div>
        )}
      </div>

      {/* Actions */}
      {(canDecide || canRefund) && (
        <div className="mt-6 bg-white rounded-lg shadow-sm border border-gray-200 p-6">
          <h3 className="text-lg font-semibold mb-4">Actions</h3>
          <div className="flex flex-wrap gap-3">
            {canDecide && (
              <>
                <button onClick={() => handleDecision('APPROVE')} disabled={acting}
                  className="flex items-center gap-2 bg-green-600 text-white px-4 py-2 rounded-lg font-medium hover:bg-green-700 disabled:opacity-50">
                  <CheckCircle className="h-4 w-4" /> Approve
                </button>
                <button onClick={() => handleDecision('REJECT')} disabled={acting}
                  className="flex items-center gap-2 bg-red-600 text-white px-4 py-2 rounded-lg font-medium hover:bg-red-700 disabled:opacity-50">
                  <XCircle className="h-4 w-4" /> Reject
                </button>
                <button onClick={() => handleDecision('MANUAL_REVIEW')} disabled={acting}
                  className="flex items-center gap-2 bg-yellow-600 text-white px-4 py-2 rounded-lg font-medium hover:bg-yellow-700 disabled:opacity-50">
                  <Eye className="h-4 w-4" /> Manual Review
                </button>
              </>
            )}
            {canRefund && (
              <button onClick={handleRefund} disabled={acting}
                className="flex items-center gap-2 bg-purple-600 text-white px-4 py-2 rounded-lg font-medium hover:bg-purple-700 disabled:opacity-50">
                <CreditCard className="h-4 w-4" /> Issue Refund
              </button>
            )}
          </div>
        </div>
      )}

      {/* Events Timeline */}
      <div className="mt-6 bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <h3 className="text-lg font-semibold mb-4">Event Trail ({events.length})</h3>
        {events.length === 0 ? (
          <p className="text-gray-500 text-sm">No events recorded</p>
        ) : (
          <div className="space-y-3">
            {events.map((e) => (
              <div key={e.eventId} className="flex items-start gap-3 p-3 bg-gray-50 rounded-lg">
                <div className="flex-1">
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-medium text-gray-900">{e.eventType?.replaceAll('_', ' ')}</span>
                    <span className="text-xs text-gray-500">by {e.actor}</span>
                  </div>
                  {e.notes && <p className="text-sm text-gray-600 mt-1">{e.notes}</p>}
                  <p className="text-xs text-gray-400 mt-1">
                    {e.createdAt ? new Date(e.createdAt).toLocaleString() : '-'}
                  </p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Refunds */}
      {refunds.length > 0 && (
        <div className="mt-6 bg-white rounded-lg shadow-sm border border-gray-200 p-6">
          <h3 className="text-lg font-semibold mb-4">Refunds</h3>
          <div className="space-y-3">
            {refunds.map((r) => (
              <div key={r.refundId} className="p-3 bg-emerald-50 border border-emerald-200 rounded-lg">
                <div className="flex justify-between items-center">
                  <span className="font-medium text-emerald-800">₹{r.refundAmount?.toLocaleString()}</span>
                  <span className="text-xs px-2 py-1 bg-emerald-100 text-emerald-700 rounded-full">{r.refundStatus}</span>
                </div>
                <p className="text-sm text-gray-600 mt-1">Ref: {r.referenceNo}</p>
                <p className="text-xs text-gray-400 mt-1">
                  {r.refundTs ? new Date(r.refundTs).toLocaleString() : '-'}
                </p>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}

function Row({ label, value }) {
  return (
    <div className="flex justify-between">
      <dt className="text-sm text-gray-500">{label}</dt>
      <dd className="text-sm font-medium text-gray-900">{value}</dd>
    </div>
  )
}
