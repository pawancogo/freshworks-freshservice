account = Account.current
unless account.workflow_enabled?
VaRule.seed(:account_id, :name, :rule_type) do |s|
  group = account.groups.select(:id).where(name: 'Release Team').first
  group_id = group ? group.id : ""
  s.account_id = account.id
  s.rule_type = Va::Config::CHANGE_VA_RULE
  s.name = "Assign standard changes to Release team"
  s.match_type = "any"
  s.filter_data = [ { :name => "change_type", :operator => "is", :value => "#{Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard]}" } ]
  s.action_data = [{ :name => "group_id", :value => "#{group_id}" }]
  s.active = false
  s.description = 'This is a sample rule which will assign standard changes to Release Team.Feel free to edit or delete this rule.'
end
end