# frozen_string_literal: true
module InstanceManagement
  module ConfigSetConstant
    INDEX_FIELDS = %w(workspace_id operation_type operation_context target_workspace_id)
    UPDATE_FIELDS = %w(workspace_id name description config_set_items removed added operation_context target_workspace_id)
    CREATE_FIELDS = %w(workspace_id name description target_account_id target_instance_id target_workspace_id operation_type operation_context)
    ITEM_FIELDS = %w(workspace_id entity_id entity_type module_type entity_api_name title action_type workspace_api_name operation_context)
    INDEX_FILTER_FIELDS = %w(created_at updated_at)
    DEFAULT_ORDER_BY = 'created_at'
    DEFAULT_ORDER_TYPE = 'desc'
    IMPORT_IN_PROGRESS_STATUS = [InstanceManagement::ConfigSet.statuses[:initiated], InstanceManagement::ConfigSet.statuses[:in_progress], InstanceManagement::ConfigSet.statuses[:import_initiated]]
  end
end
