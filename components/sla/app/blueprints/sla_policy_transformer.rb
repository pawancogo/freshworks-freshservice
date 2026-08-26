# frozen_string_literal: true

class SlaPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern
  include OlaPolicy::Constants

  def transform(result_hash, object, options = {})
    policy_type = object.parent_entity
    result_hash, self.dependency_hash = InstanceManagementTransformer.const_get("#{policy_type.capitalize}SlaPolicyTransformer").transform(result_hash, object, options)
    result_hash
  end
end
