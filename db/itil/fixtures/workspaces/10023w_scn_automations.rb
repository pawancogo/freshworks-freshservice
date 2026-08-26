def self.workspace
  Workspace.current
end

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.workspace_name
  Current.workspace_creation_seeding[:workspace_name]
end

def self.template_type
  Current.workspace_creation_seeding[:template_type]
end

def self.account
  Account.current
end

def self.common_ws_name_id
  "#{workspace_name} #{workspace_id}"
end

def self.common_groups_name(group_name)
  check_existing_groups = workspace.groups.map(&:name).to_set
  return group_name if check_existing_groups.include?(group_name)
  return "#{common_ws_name_id} - #{group_name}"
end

def self.common_groups_with_ws_name(group_name,team_name)
  group_name[team_name] || group_name["#{common_ws_name_id} - #{team_name}"]
end

def self.seed_hr_scn_ws_data
  group_name = ["HR Operations Team", "#{common_ws_name_id} - HR Operations Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
    [ "Assign to #{common_groups_name('HR Operations Team')}", 'Cases meant for the HR Operations Team are assigned in one click',
      [
        { :name => "group_id", :value => common_groups_with_ws_name(groups,"HR Operations Team") }
      ]]
  ].map do |group|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => group[0],
      :description => group[1],
      :action_data => group[2],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      },
      workspace_id: workspace_id
    }
  end
  )
end

def self.seed_it_scn_ws_data
  group_name = ["Incident Team", "Service Request Fulfillment Team", "#{common_ws_name_id} - Incident Team", "#{common_ws_name_id} - Service Request Fulfillment Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
      [ 'Assign to Incident Team', 'Requester reported incidents are assigned to Incident Management Team in a single click',
          [
            { :name => "ticket_type", :value => "Incident" },
            { :name => "group_id", :value => common_groups_with_ws_name(groups,"Incident Team")}
          ], 1],
      [ 'Mark as Service Request', 'Service Requests from requesters can be marked accordingly and assigned to Service Request Fulfillment team.',
          [
            { :name => "ticket_type", :value => "Service Request" },
            { :name => "group_id", :value => common_groups_with_ws_name(groups,"Service Request Fulfillment Team") }
          ], 2]
    ].map do |group|
      {
        :account_id => account.id,
        :rule_type => Va::Config::SCENARIO_AUTOMATION,
        :active => true,
        :name => group[0],
        :description => group[1],
        :action_data => group[2],
        :position => group[3],
        :accessible_attributes => {
          :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
        },
        workspace_id: workspace_id
      }
    end
  )
end

def self.seed_facilities_scn_ws_data
  group_name = ["Workplace Services Team", "#{common_ws_name_id} - Workplace Services Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
    [ "Assign to #{common_groups_name('Workplace Services Team')}", 'Issues meant for the Workplace Services Team are assigned in one click',
      [
        { :name => "group_id", :value => common_groups_with_ws_name(groups,"Workplace Services Team") }
      ]]
  ].map do |group|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => group[0],
      :description => group[1],
      :action_data => group[2],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      },
      workspace_id: workspace_id
    }
  end
  )
end

def self.seed_legal_scn_ws_data
  group_name = ["Legal Request Management Team", "#{common_ws_name_id} - Legal Request Management Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
    [ "Assign to #{common_groups_name('Legal Request Management Team')}", 'Requests meant for the Legal Request Management Team are assigned in one click',
      [
        { :name => "group_id", :value => common_groups_with_ws_name(groups,"Legal Request Management Team") }
      ]]
  ].map do |group|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => group[0],
      :description => group[1],
      :action_data => group[2],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      },
      workspace_id: workspace_id
    }
  end
  )
end

def self.seed_finance_scn_ws_data
  group_name = ["Payroll Team", "#{common_ws_name_id} - Payroll Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
    [ "Assign to #{common_groups_name('Payroll Team')}", 'Issues meant for the Payroll Team are assigned in one click',
      [
        { :name => "ticket_type", :value => "Incident" },
        { :name => "group_id", :value => common_groups_with_ws_name(groups,"Payroll Team") }
      ]]
  ].map do |group|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => group[0],
      :description => group[1],
      :action_data => group[2],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      },
      workspace_id: workspace_id
    }
  end
  )
end

def self.seed_all_purpose_scn_ws_data
  group_name = ["Request Management Team", "#{common_ws_name_id} - Request Management Team"]
  groups = workspace.groups.where(name: group_name).pluck(:name, :id).to_h
  ScenarioAutomation.seed_many(:account_id, :name, :workspace_id, :rule_type, [
    [ "Assign to Request Management Team", 'Requests are assigned to the right team in one click',
      [
        { :name => "group_id", :value => common_groups_with_ws_name(groups,"Request Management Team") }
      ]]
  ].map do |group|
    {
      :account_id => account.id,
      :rule_type => Va::Config::SCENARIO_AUTOMATION,
      :active => true,
      :name => group[0],
      :description => group[1],
      :action_data => group[2],
      :accessible_attributes => {
        :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      },
      workspace_id: workspace_id
    }
  end
  )
end

def self.seed_blank_tempate_scn_ws_data
  self.seed_all_purpose_scn_ws_data
end
begin
 self.send("seed_#{template_type}_scn_ws_data")
rescue => e
  Rails.logger.info "Workspace Fixtures failed in solution articles #{e&.message} and backtrace #{e&.backtrace}"
end
