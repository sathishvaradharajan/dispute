import axios from 'axios'

const api = axios.create({
  baseURL: '/api',
  headers: { 'Content-Type': 'application/json' },
})

export const createDispute = (data) => api.post('/disputes', data)
export const searchDisputes = (params) => api.get('/disputes', { params })
export const getDispute = (id) => api.get(`/disputes/${id}`)
export const decideDispute = (id, data) => api.post(`/disputes/${id}/decision`, data)
export const issueRefund = (id, data) => api.post(`/disputes/${id}/refund`, data || {})
export const healthDb = () => api.get('/health/db')
export const getCustomers = () => api.get('/customers')
export const getTransactions = (custId) =>
  api.get('/transactions', { params: custId ? { custId } : {} })

export default api
