# frozen_string_literal: true

module RestrictPlaceholdersMethods
  TICKET_RESTRICTED_PLACEHOLDER_MODULES = %w[ticket.requester ticket.actual_requester]
  PROBLEM_RESTRICTED_PLACEHOLDER_MODULES = %w[problem.requester problem.actual_requester]
  CHANGE_RESTRICTED_PLACEHOLDER_MODULES = %w[change.requester change.actual_requester]
  RELEASE_RESTRICTED_PLACEHOLDER_MODULES = %w[release.requester release.actual_requester]
  CONTRACT_RESTRICTED_PLACEHOLDER_MODULES = %w[contract.requester contract.actual_requester]

  def validate_placeholders(data, notification_type = 'ticket', restricted_placeholder_supportable_module = false)
    liquid_expression_tokens = tokenize_liquid_expressions(data)
    validate_user_fields_placeholders(liquid_expression_tokens, notification_type.upcase, restricted_placeholder_supportable_module)
  end

  def tokenize_liquid_expressions(data_json)
    data_json.scan(/{{[^}]+}}|{%[^%]+%}/)
             .map { |expression| expression.gsub(%r{</?[^>]*>}, '') }
             .map { |expression| expression.gsub(/{{|}}|{%|%}/, '').strip }
             .map { |expression| expression.split(/\s+/) }.flatten
  end

  def validate_user_fields_placeholders(liquid_expression_tokens, notification_type, restricted_placeholder_supportable_module)
    module_name = "#{notification_type}_RESTRICTED_PLACEHOLDER_MODULES"
    restricted_private_fields = Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields
    return unless Object.const_defined?("RestrictPlaceholdersMethods::#{module_name}")
    restricted_placeholder_fields = restricted_private_fields.flat_map do |field|
      Object.const_get("RestrictPlaceholdersMethods::#{module_name}").map do |placeholder_module|
        base_field = "#{placeholder_module}.#{field.name}"
        field.date_field? ? [base_field, "#{base_field}_iso"] : base_field
      end
    end.flatten

    restricted_fields = liquid_expression_tokens.select { |token| restricted_placeholder_fields.include?(token) }
    return false if restricted_fields.blank?
    return false if !Account.current.old_sandbox? && restricted_placeholder_supportable_module && current_user.privilege?(:manage_restricted_field_group_placeholders)

    restricted_fields_list = restricted_fields.uniq.join(', ')
    return restricted_fields_list
  end

  def user_fields
    ( !Account.current.old_sandbox? && User.current.privilege?(:manage_restricted_field_group_placeholders) ) ? Account.current.contact_form.all_contact_fields : Account.current.contact_form.contact_fields
  end
end
