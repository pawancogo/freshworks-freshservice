# frozen_string_literal: true

class Sandbox::Conflict::StateFlowSyncError
  include Sandbox::Utils

  def append_delete_data(diff_data, module_name, parent_id)
    diff_data[module_name][:modified] ||= {}
    diff_data, draft_case = add_stateflow_delete_data(diff_data, parent_id, module_name)
    return diff_data, draft_case
  end

  def add_stateflow_delete_data(diff_data, parent_id, module_name)
    account = Account.current
    prod_account_id = Account.current.prod_account_id
    draft_case = false
    Sharding.select_shard_of(prod_account_id) do
      prod_account = Account.fetch_by_id(prod_account_id).make_current
      ActsAsTenant.current_tenant = Account.current
      # fetching stateflow which has been first republished
      prod_stateflow = stateflow = prod_account.stateflows.find_by(id: parent_id)
      # fetching latest active stateflow post republish
      while prod_stateflow.present? && (prod_stateflow.status != StateMachine::StateFlow::STATES[:active] || prod_stateflow.status != StateMachine::StateFlow::STATES[:inactive]) do
        prod_stateflow = prod_account.stateflows.find_by(parent_id: prod_stateflow.id)
        stateflow = prod_stateflow if prod_stateflow.present?
      end
      if stateflow.present?
        draft_case = true if stateflow.status == StateMachine::StateFlow::STATES[:draft]
        diff_data[module_name][:modified]["#{stateflow.parent_id}.txt"] = {name: [stateflow.name, "#{stateflow.name} - old #{Time.now.to_i}"], status: [StateMachine::StateFlow::STATES[:active], StateMachine::StateFlow::STATES[:archive]]} if stateflow.parent_id.present? && stateflow.status == StateMachine::StateFlow::STATES[:draft]
        diff_data[module_name][:modified]["#{stateflow.id}.txt"] = {name: [stateflow.name, "#{stateflow.name} - #{Time.now.to_i}"], status: [stateflow.status, StateMachine::StateFlow::STATES[:archive]]}
      end
      # add_stateflow_dep_delete_data(diff_data, stateflow)
    end
    account.make_current
    ActsAsTenant.current_tenant = Account.current
    return diff_data, draft_case
  end

  def invalid_config_update(sf_data, id)
    false
  end

  def add_stateflow_dep_delete_data(diff_data, prod_active_stateflow)
    return diff_data if prod_active_stateflow.blank?
    dep_mod_data = prod_active_stateflow.safe_send(:state_transitions)
    dep_mod_data.each do |dep_data|
      diff_data['state_machine/state_transition'] ||= {}
      diff_data['state_machine/state_transition'][:deleted] ||= {}
      dep_data_id = "#{prod_active_stateflow.id}_#{dep_data.id}.txt"
      diff_data['state_machine/state_transition'][:deleted][dep_data_id] = {id: dep_data_id}
    end
  end
end
