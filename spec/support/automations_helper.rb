module AutomationsHelper
  include Va::Config

  def create_scn_automation_rule (params={})
    va_rule=FactoryBot.build(:scn_automation, :name=>"created by #{Faker::Name.name}", :description=>Faker::Lorem.sentence(word_count: 2),
                          :action_data => params[:action_data] || [{:name=> "priority", :value=>"3"}],
                          :account_id=>params[:account_id],
                          rule_type: Va::Config::SCENARIO_AUTOMATION, workspace_id: params[:workspace_id] || Workspace.primary_workspace_display_id)
    va_rule.save(validate: false)
    accessible=va_rule.create_accessible(:access_type=>params[:accessible_attributes][:access_type])
    if(params[:accessible_attributes][:access_type]== Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups])
      accessible.create_group_accesses(params[:accessible_attributes][:group_ids])
    elsif(params[:accessible_attributes][:access_type]== Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users])
      accessible.create_user_accesses(params[:accessible_attributes][:user_ids])
    end
    va_rule
  end

  def get_scenario_automation_params( params = {} )
    {
      account_id: params[:account_id] || @account.id,
      action_data: params[:action_data],
      accessible_attributes: {
        access_type: params[:access_type] || Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
        user_ids: params[:agent_id]
      }
    }
  end

  def create_dispatchr_rule (params={})

    va_rule=FactoryBot.build(:va_rule, :name=>"created by #{Faker::Name.name}", :description=>Faker::Lorem.sentence(word_count: 2),
                          :action_data => [{:name=> "priority", :value=>"3"}],
                          :filter_data => [{:name=>"ticket_type", :operator=>"is", :value=>"Question"}],
                          :account_id=>params[:account_id],
                          :rule_type=>Va::Config::BUSINESS_RULE)
    va_rule.save(validate: false)
    va_rule

  end

  def create_supervisor_rule (params={})

    va_rule=FactoryBot.build(:va_rule, :name=>"created by #{Faker::Name.name}", :description=>Faker::Lorem.sentence(word_count: 2),
                          :action_data => [{:name=> "priority", :value=>"3"}],
                          :filter_data => [{:name=>"ticket_type", :operator=>"is", :value=>"Question"}],
                          :account_id=>params[:account_id],
                          :rule_type=>Va::Config::SUPERVISOR_RULE)
    va_rule.save(validate: false)
    va_rule

  end

  def create_observer_rule (params={})

    va_rule=FactoryBot.build(:va_rule, :name=>"created by #{Faker::Name.name}", :description=>Faker::Lorem.sentence(word_count: 2),
                          :action_data => [{:name=> "priority", :value=>"3"}],
                          :filter_data => {:events=>[{:name=>"priority", :from=>"--", :to=>"--"}],:performer=>{"type"=>"1"},:conditions=>[{:name=>"ticket_type", :operator=>"is", :value=>"Problem"}]},
                          :account_id=>params[:account_id],
                          :rule_type=>Va::Config::OBSERVER_RULE)
    va_rule.save(validate: false)
    va_rule

  end

  def create_custom_supervisor_rule(action_data, filter_data, based_on = 1, match_type = "all", workspace_id = nil)
    action_data = action_data.is_a?(Array) ? action_data : [action_data]
    test_supervisor_rule = FactoryBot.build(:va_rule, name: "created by #{Faker::Name.name}",
                                              description: Faker::Lorem.sentence(word_count: 2),
                                              action_data: action_data,
                                              filter_data: filter_data.push({ based_on: based_on }),
                                              account_id: Account.current.id,
                                              match_type: match_type,
                                              rule_type: Va::Config::SUPERVISOR_RULE)
    test_supervisor_rule.workspace_id = workspace_id if workspace_id.present?
    test_supervisor_rule.save(validate: false)
    test_supervisor_rule
  end

  def create_ticket_custom_status(name = 'custom status', stop_sla_timer = true)
    status_field = @account.ticket_fields.find_by(name: 'status')
    last_status = Helpdesk::TicketStatus.last
    status_values = FactoryBot.build(:ticket_statuses,  account_id: @account.id, name: name,
                                      customer_display_name: name,
                                      stop_sla_timer: stop_sla_timer,
                                      position: last_status.position + 1,
                                      status_id: last_status.status_id + 1,
                                      ticket_field_id: status_field.id)
    status_values.save
    status_values
  end
end
