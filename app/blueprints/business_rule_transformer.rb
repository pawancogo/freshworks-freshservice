# frozen_string_literal: true

class BusinessRuleTransformer < InstanceManagementTransformer
  include BusinessRules::Constants

  def transform(result_hash, object, options = {})
    return result_hash if object.blank?
    business_rule_type = MODULE_TYPE_BY_KEY[object.module_type].to_s.camelize
    result_hash, self.dependency_hash = ActiveRecord::Base.const_get("#{business_rule_type}BusinessRuleTransformer").transform(result_hash, object, options)
    super
  end
end
