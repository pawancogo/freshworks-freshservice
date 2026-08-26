# frozen_string_literal: true

class Sandbox::Conflict::WorkflowSyncError
  include Sandbox::Utils

  def append_delete_data(diff_data, module_name, parent_id)
    diff_data[module_name][:modified] ||= {}
    diff_data, draft_case = add_workflow_delete_data(diff_data, parent_id, module_name)
    return diff_data, draft_case
  end

  def add_workflow_delete_data(diff_data, parent_id, module_name)
    account = Account.current
    prod_account_id = Account.current.prod_account_id
    draft_case = false
    Sharding.select_shard_of(prod_account_id) do
      prod_account = Account.fetch_by_id(prod_account_id).make_current
      ActsAsTenant.current_tenant = Account.current
      # fetching first workflow which has been republished
      prod_workflow = workflow = prod_account.workflows.find_by(id: parent_id)
      # fetching latest active workflow post republish
      while prod_workflow.present? && (prod_workflow.status != Workflow::STATES[:active] || prod_workflow.status != Workflow::STATES[:inactive]) do
        prod_workflow = prod_account.workflows.find_by(parent_id: prod_workflow.id)
        workflow = prod_workflow if prod_workflow.present?
      end
      if workflow.present?
        draft_case = true if workflow.status == Workflow::STATES[:draft]
        diff_data[module_name][:modified]["#{workflow.parent_id}.txt"] = {name: [workflow.name, "#{workflow.name} - old #{Time.now.to_i}"], status: [Workflow::STATES[:active], Workflow::STATES[:archive]], position: [workflow.position, nil]} if workflow.parent_id.present? && workflow.status == Workflow::STATES[:draft]
        diff_data[module_name][:modified]["#{workflow.id}.txt"] = {name: [workflow.name, "#{workflow.name} - #{Time.now.to_i}"], status: [workflow.status, Workflow::STATES[:archive]], position: [workflow.position, nil]}
      end

      # add_workflow_dep_delete_data(diff_data, workflow, 'event')
      # add_workflow_dep_delete_data(diff_data, workflow, 'node')
    end
    account.make_current
    ActsAsTenant.current_tenant = Account.current
    return diff_data, draft_case
 end

  def invalid_config_update(workflow_data, id)
    workflow_data.present? && workflow_data.dig(:sync_error, "#{id}.txt").present? && workflow_data[:sync_error]["#{id}.txt"].key?(:invalid_update)
  end

  def add_workflow_dep_delete_data(diff_data, prod_active_workflow, dep_mod)
    return diff_data if prod_active_workflow.blank?
    dep_mod_data = prod_active_workflow.safe_send(dep_mod.pluralize)
    dep_mod_data.each do |dep_data|
      diff_data["workflow/workflow_#{dep_mod}"] ||= {}
      diff_data["workflow/workflow_#{dep_mod}"][:deleted] ||= {}
      dep_data_id = "#{prod_active_workflow.id}_#{dep_data.id}.txt"
      diff_data["workflow/workflow_#{dep_mod}"][:deleted][dep_data_id] = {id: dep_data_id}
    end
  end
end
