# frozen_string_literal: true

class WorkflowTransformer < InstanceManagementTransformer

  def transform(result_hash, object, options = {})
    workflow_type = object.safe_send(:config_module_name)
    ActiveRecord::Base.const_get("#{workflow_type}Transformer").transform(result_hash, object, options)
  end

  def transform_dependency(result_hash, object, options = {})
    return {} if object.blank?
    workflow_type = object.safe_send(:config_module_name)
    ActiveRecord::Base.const_get("#{workflow_type}Transformer").transform_dependency(result_hash, object, options)
  end
end
