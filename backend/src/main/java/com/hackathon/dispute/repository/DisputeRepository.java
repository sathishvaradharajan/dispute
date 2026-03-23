package com.hackathon.dispute.repository;

import com.hackathon.dispute.model.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.SqlOutParameter;
import org.springframework.jdbc.core.SqlParameter;
import org.springframework.jdbc.core.simple.SimpleJdbcCall;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.sql.Types;
import java.util.*;

@Repository
public class DisputeRepository {

    private final JdbcTemplate jdbc;

    public DisputeRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // ── Row Mappers ──────────────────────────────────────────

    private final RowMapper<Dispute> disputeMapper = (rs, rowNum) -> {
        Dispute d = new Dispute();
        d.setDisputeId(rs.getInt("dispute_id"));
        d.setTxnId(rs.getInt("txn_id"));
        d.setCustId(rs.getInt("cust_id"));
        d.setDisputeType(rs.getString("dispute_type"));
        d.setClaimAmount(rs.getBigDecimal("claim_amount"));
        d.setStatus(rs.getString("status"));
        d.setCreatedAt(rs.getTimestamp("created_at").toLocalDateTime());
        d.setUpdatedAt(rs.getTimestamp("updated_at").toLocalDateTime());
        return d;
    };

    private final RowMapper<Transaction> txnMapper = (rs, rowNum) -> {
        Transaction t = new Transaction();
        t.setTxnId(rs.getInt("txn_id"));
        t.setAcctId(rs.getInt("acct_id"));
        t.setAmount(rs.getBigDecimal("amount"));
        t.setCurrency(rs.getString("currency"));
        t.setTxnTs(rs.getTimestamp("txn_ts").toLocalDateTime());
        t.setMerchant(rs.getString("merchant"));
        t.setStatus(rs.getString("status"));
        t.setCreatedAt(rs.getTimestamp("created_at").toLocalDateTime());
        return t;
    };

    private final RowMapper<DisputeEvent> eventMapper = (rs, rowNum) -> {
        DisputeEvent e = new DisputeEvent();
        e.setEventId(rs.getInt("event_id"));
        e.setDisputeId(rs.getInt("dispute_id"));
        e.setEventType(rs.getString("event_type"));
        e.setActor(rs.getString("actor"));
        e.setNotes(rs.getString("notes"));
        e.setCreatedAt(rs.getTimestamp("created_at").toLocalDateTime());
        return e;
    };

    private final RowMapper<Refund> refundMapper = (rs, rowNum) -> {
        Refund r = new Refund();
        r.setRefundId(rs.getInt("refund_id"));
        r.setDisputeId(rs.getInt("dispute_id"));
        r.setRefundAmount(rs.getBigDecimal("refund_amount"));
        r.setRefundTs(rs.getTimestamp("refund_ts").toLocalDateTime());
        r.setRefundStatus(rs.getString("refund_status"));
        r.setReferenceNo(rs.getString("reference_no"));
        return r;
    };

    private final RowMapper<Customer> customerMapper = (rs, rowNum) -> {
        Customer c = new Customer();
        c.setCustId(rs.getInt("cust_id"));
        c.setName(rs.getString("name"));
        c.setKycStatus(rs.getString("kyc_status"));
        c.setCreatedAt(rs.getTimestamp("created_at").toLocalDateTime());
        return c;
    };

    // ── Stored Procedure Calls ───────────────────────────────

    public Map<String, Object> createDispute(int txnId, int custId, String disputeType,
            BigDecimal claimAmount, String actor) {
        SimpleJdbcCall call = new SimpleJdbcCall(jdbc)
                .withCatalogName("pkg_dispute")
                .withProcedureName("sp_create_dispute")
                .withoutProcedureColumnMetaDataAccess()
                .declareParameters(
                        new SqlParameter("p_txn_id", Types.NUMERIC),
                        new SqlParameter("p_cust_id", Types.NUMERIC),
                        new SqlParameter("p_dispute_type", Types.VARCHAR),
                        new SqlParameter("p_claim_amount", Types.NUMERIC),
                        new SqlParameter("p_actor", Types.VARCHAR),
                        new SqlOutParameter("p_dispute_id", Types.NUMERIC),
                        new SqlOutParameter("p_status", Types.VARCHAR),
                        new SqlOutParameter("p_message", Types.VARCHAR));

        Map<String, Object> params = new HashMap<>();
        params.put("p_txn_id", txnId);
        params.put("p_cust_id", custId);
        params.put("p_dispute_type", disputeType);
        params.put("p_claim_amount", claimAmount);
        params.put("p_actor", actor != null ? actor : "CUSTOMER");

        return call.execute(params);
    }

    public Map<String, Object> decideDispute(int disputeId, String decision, String actor) {
        SimpleJdbcCall call = new SimpleJdbcCall(jdbc)
                .withCatalogName("pkg_dispute")
                .withProcedureName("sp_decide_dispute")
                .withoutProcedureColumnMetaDataAccess()
                .declareParameters(
                        new SqlParameter("p_dispute_id", Types.NUMERIC),
                        new SqlParameter("p_decision", Types.VARCHAR),
                        new SqlParameter("p_actor", Types.VARCHAR),
                        new SqlOutParameter("p_message", Types.VARCHAR));

        Map<String, Object> params = new HashMap<>();
        params.put("p_dispute_id", disputeId);
        params.put("p_decision", decision);
        params.put("p_actor", actor != null ? actor : "AGENT");

        return call.execute(params);
    }

    public Map<String, Object> issueRefund(int disputeId, String actor) {
        SimpleJdbcCall call = new SimpleJdbcCall(jdbc)
                .withCatalogName("pkg_dispute")
                .withProcedureName("sp_issue_refund")
                .withoutProcedureColumnMetaDataAccess()
                .declareParameters(
                        new SqlParameter("p_dispute_id", Types.NUMERIC),
                        new SqlParameter("p_actor", Types.VARCHAR),
                        new SqlOutParameter("p_refund_id", Types.NUMERIC),
                        new SqlOutParameter("p_message", Types.VARCHAR));

        Map<String, Object> params = new HashMap<>();
        params.put("p_dispute_id", disputeId);
        params.put("p_actor", actor != null ? actor : "SYSTEM");

        return call.execute(params);
    }

    // ── Query Methods ────────────────────────────────────────

    public Dispute findDisputeById(int disputeId) {
        List<Dispute> list = jdbc.query(
                "SELECT * FROM dispute WHERE dispute_id = ?", disputeMapper, disputeId);
        return list.isEmpty() ? null : list.get(0);
    }

    public List<Dispute> searchDisputes(Integer custId, String status) {
        StringBuilder sql = new StringBuilder("SELECT * FROM dispute WHERE 1=1");
        List<Object> args = new ArrayList<>();

        if (custId != null) {
            sql.append(" AND cust_id = ?");
            args.add(custId);
        }
        if (status != null && !status.isEmpty()) {
            sql.append(" AND status = ?");
            args.add(status.toUpperCase());
        }
        sql.append(" ORDER BY created_at DESC");

        return jdbc.query(sql.toString(), disputeMapper, args.toArray());
    }

    public Transaction findTransactionById(int txnId) {
        List<Transaction> list = jdbc.query(
                "SELECT * FROM txn WHERE txn_id = ?", txnMapper, txnId);
        return list.isEmpty() ? null : list.get(0);
    }

    public List<DisputeEvent> findEventsByDisputeId(int disputeId) {
        return jdbc.query(
                "SELECT * FROM dispute_event WHERE dispute_id = ? ORDER BY created_at",
                eventMapper, disputeId);
    }

    public List<Refund> findRefundsByDisputeId(int disputeId) {
        return jdbc.query(
                "SELECT * FROM refund WHERE dispute_id = ? ORDER BY refund_ts",
                refundMapper, disputeId);
    }

    public List<Customer> findAllCustomers() {
        return jdbc.query("SELECT * FROM customer ORDER BY cust_id", customerMapper);
    }

    public List<Transaction> findTransactions(Integer custId) {
        if (custId != null) {
            return jdbc.query(
                    "SELECT t.* FROM txn t JOIN account a ON a.acct_id = t.acct_id WHERE a.cust_id = ? ORDER BY t.txn_ts DESC",
                    txnMapper, custId);
        }
        return jdbc.query("SELECT * FROM txn ORDER BY txn_ts DESC", txnMapper);
    }

    public Map<String, Integer> getTableCounts() {
        Map<String, Integer> counts = new LinkedHashMap<>();
        String[] tables = { "customer", "account", "txn", "dispute", "dispute_event", "refund" };
        for (String table : tables) {
            Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM " + table, Integer.class);
            counts.put(table, count != null ? count : 0);
        }
        return counts;
    }

    public boolean checkDbConnectivity() {
        try {
            jdbc.queryForObject("SELECT 1 FROM dual", Integer.class);
            return true;
        } catch (Exception e) {
            return false;
        }
    }
}
