account = Account.current

unless account.workflow_enabled?
VaRule.seed(:account_id, :name, :rule_type) do |s|
  s.account_id = account.id
  s.rule_type = Va::Config::BUSINESS_RULE
  s.name = "Send approval mail to the department head when a Service request is created"
  s.match_type = "any"
  s.filter_data = [ { :name => "ticket_type", :operator => "is", :value => "Service Request" } ]
  s.action_data = [{ :name => "send_approval_mail", :value => "0" }]
  s.active = true
  s.description = 'This is a sample rule which will send approval mail to department head when a service request is created.Feel free to edit or delete this rule'
end
end