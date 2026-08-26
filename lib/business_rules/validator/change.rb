# frozen_string_literal: true

module BusinessRules::Validator::Change # this will be included in executor class as self methods and called in exec_controller_methods before execution
  include BusinessRules::Validator::Base

  def validate(options = {})
    change_business_rules_enabled?(options[:module_type], options[:is_mobile])
  end

  def change_business_rules_enabled?(module_type, is_mobile)
    itil_feature_check? && br_feature_check? && !is_mobile && get_rules_count(module_type) > 0
  end

  def itil_feature_check?
    current_account.itil_enabled?
  end
end
