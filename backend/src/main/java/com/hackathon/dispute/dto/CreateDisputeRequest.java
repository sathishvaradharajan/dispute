package com.hackathon.dispute.dto;

import java.math.BigDecimal;

public class CreateDisputeRequest {
    private Integer txnId;
    private Integer custId;
    private String disputeType;
    private BigDecimal claimAmount;
    private String actor;

    public Integer getTxnId() { return txnId; }
    public void setTxnId(Integer txnId) { this.txnId = txnId; }

    public Integer getCustId() { return custId; }
    public void setCustId(Integer custId) { this.custId = custId; }

    public String getDisputeType() { return disputeType; }
    public void setDisputeType(String disputeType) { this.disputeType = disputeType; }

    public BigDecimal getClaimAmount() { return claimAmount; }
    public void setClaimAmount(BigDecimal claimAmount) { this.claimAmount = claimAmount; }

    public String getActor() { return actor; }
    public void setActor(String actor) { this.actor = actor; }
}
