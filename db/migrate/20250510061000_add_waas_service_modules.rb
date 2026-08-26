class AddWaasServiceModules < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    service = InstanceService.find_or_create_by(
      name: 'workflow_service',
      host_url: 'http://waas.freshservice.internal/api/channel/automator/sandbox-management/sdk',
      is_remote: true
    )
    service.save!
    module_mapping = InstanceServiceModuleMapping.find_or_create_by(
      instance_service_id: service.id,
      module_name: 'WorkflowService::Workflow',
      module_config_name: 'WorkflowServiceConfiguration',
      module_config_data: {
        group: "Workflow",
        local: true,
        global: false,
        sub_group: "EventWorkflow",
        reorderable: true,
        has_dependency: true,
        admin_home_exclude: false,
        url: "/ws/%{workspace_id}/admin/alert_automators/%{entity_id}",
        flags_required: ['er_waas_sdk_onboarding']
      },
      prev_module_config: 'AssetEventWorkflowConfiguration',
      status: 'inactive',
      prev_ui_module_config: 'AssetEventWorkflowConfiguration'
    )
    module_mapping.save!
  end

  def self.down
    service = InstanceService.find_by(name: 'workflow_service')
    service.instance_service_modules.destroy_all
    service.destroy!
  end
end
