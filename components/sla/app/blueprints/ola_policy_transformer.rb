# frozen_string_literal: true

class OlaPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern
  include OlaPolicy::Constants

  def transform(result_hash, object, options = {})
    policy_type = PARENT_ENTITY_KEY_TO_VALUE_MAP[object.parent_entity]
    result_hash, self.dependency_hash = InstanceManagementTransformer.const_get("#{policy_type.capitalize}OlaPolicyTransformer").transform(result_hash, object, options)
    result_hash
  end
end
