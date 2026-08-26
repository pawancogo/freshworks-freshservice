# frozen_string_literal: true

require "#{Rails.root}/spec/support/state_flow_helper.rb"
module StateFlowSandboxHelper
  include StateFlowHelper
  ACTIONS = [:added, :modified]

  def stateflow_data
    stateflow_data = {"state_machine/state_flow": {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_stateflow_data")
      if data.empty?
        stateflow_data['state_machine/state_flow'.to_sym].delete(action)
      else
        stateflow_data['state_machine/state_flow'.to_sym][action] = data
      end
    end
    stateflow_data
  end

  def added_stateflow_data
    added_stateflow_data = {}
    state_flow = create_state_flow(3, Account.current)
    added_stateflow_data.merge!({"#{state_flow.id}.txt": Hash[state_flow.attributes.except('account_id', 'created_at', 'updated_at')]})
    added_stateflow_data
  end

  def modified_stateflow_data
    state_flow = Account.current.stateflows.first
    return {} unless state_flow
    old_value = state_flow.status
    state_flow.status = StateMachine::StateFlow::STATES[:inactive]
    state_flow.save ? {"#{state_flow.id}.txt": {status: [old_value , state_flow.status]}} : {}
  end

  def stateflow_sync_error_data
    state_flows = Account.current.stateflows.order(created_at: :asc).limit(2)
    state_flows.each do |state_flow|
      state_flow.status = Workflow::STATES[:archive]
      state_flow.save
      state_flow_child = create_state_flow(3, Account.current)
      state_flow_child.parent_id = state_flow.id
      state_flow_child.save
    end
  end

  def stateflow_sync_error_hash
    conflict_data = {production: [], sandbox: []}
    state_flow_ids = Account.current.stateflows.order(created_at: :desc).limit(2).ids
    conflict_data[:production] << "parent, state_machine/state_flow, #{state_flow_ids.first}, sync_error"
    conflict_data[:sandbox] << "parent, state_machine/state_flow, #{state_flow_ids.last}, sync_error"
    conflict_data
  end
end
