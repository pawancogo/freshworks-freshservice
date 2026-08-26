# frozen_string_literal: true
module IntelligentAssignment
  class PolicyTransformer < InstanceManagementTransformer
    include ::  InstanceManagement::BaseConditionTransformationConcern
    def transform(result_hash, object, options = {})
      policy_type = object.module_type
      klass = IntelligentAssignment.const_get("#{policy_type.camelize}PolicyTransformer")
      transformer = klass.new(policy: object, options: options)
      _, _ = transformer.transform(result_hash)
    end
  end
end
