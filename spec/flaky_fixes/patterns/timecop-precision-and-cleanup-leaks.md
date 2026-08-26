# Timecop Precision and Cleanup Leaks
**Contributors**: anupama, arul pragasam

**Symptom**: 
1. Tests checking SLA `frDueBy` or scheduled jobs fail because the time drifts by milliseconds between model update and expectation.
2. `Timecop.freeze` without `Timecop.return` leaks frozen time to subsequent tests.

**Before:**
```ruby
ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
expected_fr_due_by = sla_detail.calculate_frDue_by(ticket.created_at, total_time_worked, business_calendar)
expect(ticket.frDueBy).to eq(expected_fr_due_by)
```

**After:**
```ruby
Timecop.freeze do
  ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
  expected_fr_due_by = sla_detail.calculate_frDue_by(ticket.created_at, total_time_worked, business_calendar)
  expect(ticket.frDueBy).to eq(expected_fr_due_by)
end
```

**Why**: Time-sensitive computations depend on `Time.now`. If the test takes a few milliseconds to execute between setting up the model and asserting the result, the computed times won't strictly match. Wrapping logic in `Timecop.freeze do ... end` (or `freeze_time`) solves both the precision drift and automatically guarantees cleanup after the block executes, preventing state leaks.
