account = Account.current

PriorityMatrix.seed(:account_id) do |p|
	p.account_id = account.id
	p.priority_values = TicketConstants::URGENCY_IMPACT_VALUES
	p.enabled = true
end