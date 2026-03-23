package com.hackathon.dispute.model;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public class Refund {
    private Integer refundId;
    private Integer disputeId;
    private BigDecimal refundAmount;
    private LocalDateTime refundTs;
    private String refundStatus;
    private String referenceNo;

    public Integer getRefundId() { return refundId; }
    public void setRefundId(Integer refundId) { this.refundId = refundId; }

    public Integer getDisputeId() { return disputeId; }
    public void setDisputeId(Integer disputeId) { this.disputeId = disputeId; }

    public BigDecimal getRefundAmount() { return refundAmount; }
    public void setRefundAmount(BigDecimal refundAmount) { this.refundAmount = refundAmount; }

    public LocalDateTime getRefundTs() { return refundTs; }
    public void setRefundTs(LocalDateTime refundTs) { this.refundTs = refundTs; }

    public String getRefundStatus() { return refundStatus; }
    public void setRefundStatus(String refundStatus) { this.refundStatus = refundStatus; }

    public String getReferenceNo() { return referenceNo; }
    public void setReferenceNo(String referenceNo) { this.referenceNo = referenceNo; }
}
