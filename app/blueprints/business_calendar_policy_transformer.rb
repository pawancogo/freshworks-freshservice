# frozen_string_literal: true

class BusinessCalendarPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern

  def transform(result_hash, object, options = {})
    policy_type = object.module_type
    result_hash, self.dependency_hash = InstanceManagementTransformer.const_get("#{policy_type.capitalize}BusinessCalendarPolicyTransformer").transform(result_hash, object, options)
    result_hash
  end
end
