# frozen_string_literal: true

class WorkloadBlueprint < ApplicationBlueprint
  view :settings do
    field :enabled
    field :workload_settings do |obj|
      settings_hash = { allocation_levels: obj[:workload_settings][:allocation_levels] }
      wf_mapping_ids = obj[:workload_settings][:workflow_mappings]&.values
      if wf_mapping_ids.present?
        allowed_workflows = Account.current.workflows.where(id: wf_mapping_ids).group_by(&:id)
        workflows_map = obj[:workload_settings][:workflow_mappings].map do |module_name, wf_id|
          workflow_id = wf_id.to_i
          next unless allowed_workflows.key?(workflow_id)
          workflow = allowed_workflows[workflow_id].first
          mapping_hash = { id: workflow_id, type: module_name, status: workflow.status }
          mapping_hash.merge(workspace_id: workflow.workspace_id)
        end.compact
        settings_hash.merge!(workflow_mappings: workflows_map)
      end
      settings_hash
    end
  end
end
