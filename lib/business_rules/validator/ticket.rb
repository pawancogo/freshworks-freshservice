# frozen_string_literal: true

module BusinessRules::Validator::Ticket
  include BusinessRules::Validator::Base

  def validate(options = {})
    ticket_business_rules_enabled?(options[:module_type]) && !(options[:is_association] && !BusinessRules::Constants::SUPPORTED_ASSOCIATIONS.key?(options[:association_type]))
  end

  def ticket_business_rules_enabled?(module_type)
    br_feature_check? && get_rules_count(module_type) > 0
  end
end
