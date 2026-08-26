account = Account.current
account.technicians.except(:order).first.make_current

groups = Hash[account.groups.where(name: ["Incident Team", "Service Request Fulfillment Team"]).pluck(:name, :id)]
ScenarioAutomation.seed_many(:account_id, :name, :rule_type, [
    [ 'Assign to Incident Team', 'Requester reported incidents are assigned to Incident Management Team in a single click',
        [
          { :name => "ticket_type", :value => "Incident" },
          { :name => "group_id", :value => groups["Incident Team"] }
        ], 1],
    [ 'Mark as Service Request', 'Service Requests from requesters can be marked accordingly and assigned to Service Request Fulfillment team.',
        [
          { :name => "ticket_type", :value => "Service Request" },
          { :name => "group_id", :value => groups["Service Request Fulfillment Team"] }
        ], 2]
  ].map do |f|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => f[0],
      :description => f[1],
      :action_data => f[2],
      :position => f[3],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      }
    }
  end
)
User.reset_current
