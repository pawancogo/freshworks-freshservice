account = Account.current

VaRule.seed(:account_id, :name, :rule_type) do |s|
  s.account_id = account.id
  s.rule_type = Va::Config::SUPERVISOR_RULE
  s.name = "Automatically close resolved tickets after 48 hours"
  s.match_type = "all"
  s.filter_data = [
      { :name => "status", :operator => "is", :value => ::Ticket::TicketField::TicketStatus::RESOLVED },
      { :name => "resolved_at", :operator => "greater_than", :value => 48 } ]
  s.action_data = [
      { :name => "status", :value => ::Ticket::TicketField::TicketStatus::CLOSED } ]
  s.active = true
  s.position = 1
  s.description = 'This rule will close all the resolved tickets after 48 hours.'
end
