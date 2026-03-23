package com.hackathon.dispute.model;

import java.time.LocalDateTime;

public class DisputeEvent {
    private Integer eventId;
    private Integer disputeId;
    private String eventType;
    private String actor;
    private String notes;
    private LocalDateTime createdAt;

    public Integer getEventId() { return eventId; }
    public void setEventId(Integer eventId) { this.eventId = eventId; }

    public Integer getDisputeId() { return disputeId; }
    public void setDisputeId(Integer disputeId) { this.disputeId = disputeId; }

    public String getEventType() { return eventType; }
    public void setEventType(String eventType) { this.eventType = eventType; }

    public String getActor() { return actor; }
    public void setActor(String actor) { this.actor = actor; }

    public String getNotes() { return notes; }
    public void setNotes(String notes) { this.notes = notes; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
