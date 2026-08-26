# frozen_string_literal: true
module BusinessRules::Validator::ServiceRequest
  include BusinessRules::Validator::Base

  def validate(options = {})
    service_request_business_rules_enabled?(options[:module_type], options[:is_mobile])
  end

  def service_request_business_rules_enabled?(module_type, is_mobile)
    br_feature_check? && !is_mobile && get_rules_count(module_type) > 0
  end

  def validate_show_hide(entity)
    br_feature_check? && entity.try(:service_request?).present?
  end
end
