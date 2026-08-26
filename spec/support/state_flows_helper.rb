# frozen_string_literal: true
module StateFlowsHelper
  def add_state_flow(status, options = {})
    ActsAsTenant.current_tenant = @account.make_current
    @state_flow = FactoryBot.build(:state_flows, "condition_data": [{ "name": "change_type", "value": 2, "operator": "is" }],
                                    "state_list": options[:state_list] || [1, 3, 5, 2], "account_id": @account.id, "status": status,
                                    "name": (Faker::Lorem.words(number: 5).join("")).capitalize,
                                    "state_properties": options[:state_properties]
    )
    transition1 = add_state_transitions({ from_state: 1, to_state: 3 })
    transition2 = add_state_transitions({ from_state: 1, to_state: 2 })

    @state_flow.state_transitions = [transition1, transition2]
    @state_flow.save!
    @state_flow
  end

  def add_state_transitions(options = {})
    FactoryBot.build(:state_transitions,
                      state_flow_id: options[:state_flow_id] || 1,
                      from_state: options[:from_state] || 1,
                      to_state: options[:to_state] || 2,
                      account_id: @account.id
    )
  end
end
