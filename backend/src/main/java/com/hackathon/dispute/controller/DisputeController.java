package com.hackathon.dispute.controller;

import com.hackathon.dispute.dto.CreateDisputeRequest;
import com.hackathon.dispute.dto.DecisionRequest;
import com.hackathon.dispute.dto.RefundRequest;
import com.hackathon.dispute.model.*;
import com.hackathon.dispute.repository.DisputeRepository;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api")
public class DisputeController {

    private final DisputeRepository repo;

    public DisputeController(DisputeRepository repo) {
        this.repo = repo;
    }

    // POST /api/disputes – create dispute
    @PostMapping("/disputes")
    public ResponseEntity<Map<String, Object>> createDispute(@RequestBody CreateDisputeRequest req) {
        if (req.getTxnId() == null || req.getCustId() == null
                || req.getDisputeType() == null || req.getClaimAmount() == null) {
            return ResponseEntity.badRequest().body(
                    Map.of("error", "Missing required fields: txnId, custId, disputeType, claimAmount"));
        }

        Map<String, Object> result = repo.createDispute(
                req.getTxnId(), req.getCustId(), req.getDisputeType(),
                req.getClaimAmount(), req.getActor());

        Integer disputeId = (Integer) result.get("p_dispute_id");
        String status = (String) result.get("p_status");
        String message = (String) result.get("p_message");

        Map<String, Object> response = new LinkedHashMap<>();
        if (disputeId == null) {
            response.put("error", message);
            response.put("status", status);
            return ResponseEntity.unprocessableEntity().body(response);
        }

        Dispute dispute = repo.findDisputeById(disputeId);
        response.put("dispute", dispute);
        response.put("message", message);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    // GET /api/disputes – search disputes
    @GetMapping("/disputes")
    public ResponseEntity<Map<String, Object>> searchDisputes(
            @RequestParam(required = false) Integer custId,
            @RequestParam(required = false) String status) {
        List<Dispute> disputes = repo.searchDisputes(custId, status);
        return ResponseEntity.ok(Map.of(
                "disputes", disputes,
                "count", disputes.size()));
    }

    // GET /api/disputes/{id} – dispute detail
    @GetMapping("/disputes/{id}")
    public ResponseEntity<Map<String, Object>> getDispute(@PathVariable("id") int id) {
        Dispute dispute = repo.findDisputeById(id);
        if (dispute == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(Map.of("error", "Dispute not found"));
        }

        Transaction txn = repo.findTransactionById(dispute.getTxnId());
        List<DisputeEvent> events = repo.findEventsByDisputeId(id);
        List<Refund> refunds = repo.findRefundsByDisputeId(id);

        Map<String, Object> detail = new LinkedHashMap<>();
        detail.put("dispute", dispute);
        detail.put("transaction", txn);
        detail.put("events", events);
        detail.put("refunds", refunds);
        return ResponseEntity.ok(detail);
    }

    // POST /api/disputes/{id}/decision – approve/reject/manual
    @PostMapping("/disputes/{id}/decision")
    public ResponseEntity<Map<String, Object>> decideDispute(
            @PathVariable("id") int id,
            @RequestBody DecisionRequest req) {
        if (req.getDecision() == null || req.getDecision().isEmpty()) {
            return ResponseEntity.badRequest().body(
                    Map.of("error", "Missing required field: decision (APPROVE/REJECT/MANUAL_REVIEW)"));
        }

        Map<String, Object> result = repo.decideDispute(id, req.getDecision(), req.getActor());
        String message = (String) result.get("p_message");

        Map<String, Object> response = new LinkedHashMap<>();
        if (message != null && (message.contains("NOT_FOUND") || message.contains("CANNOT_DECIDE")
                || message.contains("INVALID"))) {
            response.put("error", message);
            return ResponseEntity.unprocessableEntity().body(response);
        }

        Dispute dispute = repo.findDisputeById(id);
        response.put("dispute", dispute);
        response.put("message", message);
        return ResponseEntity.ok(response);
    }

    // POST /api/disputes/{id}/refund – issue refund
    @PostMapping("/disputes/{id}/refund")
    public ResponseEntity<Map<String, Object>> issueRefund(
            @PathVariable("id") int id,
            @RequestBody(required = false) RefundRequest req) {
        String actor = (req != null && req.getActor() != null) ? req.getActor() : "SYSTEM";

        Map<String, Object> result = repo.issueRefund(id, actor);
        Integer refundId = (Integer) result.get("p_refund_id");
        String message = (String) result.get("p_message");

        Map<String, Object> response = new LinkedHashMap<>();
        if (refundId == null) {
            response.put("error", message);
            return ResponseEntity.unprocessableEntity().body(response);
        }

        Dispute dispute = repo.findDisputeById(id);
        List<Refund> refunds = repo.findRefundsByDisputeId(id);
        response.put("dispute", dispute);
        response.put("refunds", refunds);
        response.put("message", message);
        return ResponseEntity.ok(response);
    }

    // GET /api/health/db – DB connectivity check
    @GetMapping("/health/db")
    public ResponseEntity<Map<String, Object>> healthDb() {
        Map<String, Object> response = new LinkedHashMap<>();
        try {
            boolean isUp = repo.checkDbConnectivity();
            if (!isUp) {
                response.put("status", "DOWN");
                return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
            }
            response.put("status", "UP");
            response.put("database", "Oracle");
            response.put("tables", repo.getTableCounts());
            return ResponseEntity.ok(response);
        } catch (Exception e) {
            response.put("status", "DOWN");
            response.put("error", e.getMessage());
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
        }
    }

    // GET /api/customers – list customers (helper)
    @GetMapping("/customers")
    public ResponseEntity<Map<String, Object>> listCustomers() {
        List<Customer> customers = repo.findAllCustomers();
        return ResponseEntity.ok(Map.of("customers", customers));
    }

    // GET /api/transactions – list transactions (helper)
    @GetMapping("/transactions")
    public ResponseEntity<Map<String, Object>> listTransactions(
            @RequestParam(required = false) Integer custId) {
        List<Transaction> transactions = repo.findTransactions(custId);
        return ResponseEntity.ok(Map.of("transactions", transactions));
    }
}
