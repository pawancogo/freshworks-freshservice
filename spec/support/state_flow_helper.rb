module StateFlowHelper
	def create_state_flow(status, account = nil, workspace_id = nil, condition_data = nil, options = {})
		begin
			account ||= @account
			ActsAsTenant.current_tenant = account
			state_flow = FactoryBot.build(:state_flows, "condition_data": condition_data ? condition_data : [{"name": 'change_type', "value": 2, "operator": 'is'}],
                                      "state_list": [1, 3, 5, 2], "account_id": account.id, "status": status)

		    tranistion1 = FactoryBot.build(:state_transitions,  "state_flow_id"=>1,
		                                                         "from_state"=>1,
		                                                         "to_state"=>3,
		                                                         "entry_criteria"=>nil,
		                                                         "action_data"=>nil,
		                                                         "account_id" => account.id)

		    tranistion2 = FactoryBot.build(:state_transitions, "state_flow_id"=>1,
		                                                         "from_state"=>1,
		                                                         "to_state"=>2,
		                                                         "entry_criteria"=>nil,
		                                                         "action_data"=>nil,
		                                                         "account_id" => account.id)
		    
		    state_flow.state_transitions = [tranistion1, tranistion2]
		    state_flow.name = options[:name] || Faker::Name.name
		    state_flow.state_properties = options[:state_properties] if options[:state_properties]
		    state_flow.state_list = options[:state_list] if options[:state_list]
		    state_flow.workspace_id = workspace_id if workspace_id.present?
		    state_flow.save!
		    state_flow
		rescue => e
			nil
		end
	end

	def create_and_add_custom_field_as_mandatory args
		custom_field = create_custom_field("change".freeze,{ field_type: args[:field_type]})
		add_custom_as_mandatory args[:state_transition], custom_field
		custom_field
	end

	def add_custom_as_mandatory state_transition, custom_field
		state_transition.entry_criteria = [{
            :fields => {
                custom_field.id => {
                    name: custom_field.name,
                    value: "",
                    operator: "is_not",
                    custom_field: true
                }
            }
        }]
        state_transition.save!
	end

end
