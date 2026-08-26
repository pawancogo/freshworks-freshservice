# frozen_string_literal: true
class Software::SaasActionFieldValidation < Catalog::RequestItemsValidation
  private

  def validate_custom_fields(display_id, params, custom_fields, is_child = false, default_fields = [], index = 0, support_portal = false, default_attachments = [])
    skip_unsupported_fields(custom_fields) if custom_fields.present?
    super
  end

  def skip_unsupported_fields(custom_fields)
    # skip validations for lookup, nested and dynamic section fields
    custom_fields.select! do |field|
      Software::SaasActionConstants::SAAS_ACTION_SUPPORTED_FIELD_TYPES.include?(field.field_type) || (field.field_type == 'custom_dropdown' && !field.has_section?)
    end
  end

  def child_item
    # overriding parent class method and leaving the method empty to bypass validations for additional items and child items
  end
end
