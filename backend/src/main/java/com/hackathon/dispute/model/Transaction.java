package com.hackathon.dispute.model;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public class Transaction {
    private Integer txnId;
    private Integer acctId;
    private BigDecimal amount;
    private String currency;
    private LocalDateTime txnTs;
    private String merchant;
    private String status;
    private LocalDateTime createdAt;

    public Integer getTxnId() { return txnId; }
    public void setTxnId(Integer txnId) { this.txnId = txnId; }

    public Integer getAcctId() { return acctId; }
    public void setAcctId(Integer acctId) { this.acctId = acctId; }

    public BigDecimal getAmount() { return amount; }
    public void setAmount(BigDecimal amount) { this.amount = amount; }

    public String getCurrency() { return currency; }
    public void setCurrency(String currency) { this.currency = currency; }

    public LocalDateTime getTxnTs() { return txnTs; }
    public void setTxnTs(LocalDateTime txnTs) { this.txnTs = txnTs; }

    public String getMerchant() { return merchant; }
    public void setMerchant(String merchant) { this.merchant = merchant; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
