# frozen_string_literal: true
class VaRuleTransformer < InstanceManagementTransformer
  RULE_TYPE_TO_TRANSFORMER = {
    3 => 'SupervisorRuleTransformer'
  }.freeze

  def transform(result_hash, object, options = {})
    return result_hash if object.blank?

    rule_transformer = RULE_TYPE_TO_TRANSFORMER[object.rule_type]
    return result_hash if rule_transformer.blank?

    result_hash, self.dependency_hash = ActiveRecord::Base.const_get(rule_transformer).transform(result_hash, object, options)
    super
  end
end
