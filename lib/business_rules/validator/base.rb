# frozen_string_literal: true

module BusinessRules::Validator::Base
  def br_feature_check?
    current_account.business_rules_enabled?
   end

  def get_rules_count(module_type)
    current_account.business_rules.send("#{module_type}_rules_count")
  end

  def current_account
    Account.current
  end
end
