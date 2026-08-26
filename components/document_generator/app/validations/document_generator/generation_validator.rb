# frozen_string_literal: true

module DocumentGenerator
  class GenerationValidator
    include DocumentGenerator::Ticket::CommonMethods

    ERROR_MESSAGES = {
      fulfillment_settings_changed: 'ticket_activities.doc_gen_via_workflow.fulfillment_option_changed',
      esignature_limit_exceeded: 'ticket_activities.doc_gen_via_workflow.credits_exhausted',
      marked_auto_gen_document: 'ticket_activities.doc_gen_via_workflow.auto_send_enabled',
      mandatory_placeholders_not_resolved: 'ticket_activities.doc_gen_via_workflow.mandatory_placeholders_not_filled',
      field_type_mismatch: 'ticket_activities.doc_gen_via_workflow.field_type_mismatch',
      unknown_error: 'ticket_activities.doc_gen_via_workflow.unknown_error'
    }.freeze

    def self.validate(...)
      new(...).validate
    end

    def initialize(requested_item, resolved_props: nil, skip_auto_gen_check: false)
      @requested_item = requested_item
      @item = requested_item.item
      @service_request = requested_item.service_request
      @resolved_props = resolved_props
      @skip_auto_gen_check = skip_auto_gen_check
    end

    def validate
      return Result.error(error_message_for(:fulfillment_settings_changed)) unless @item.document?
      return Result.error(error_message_for(:esignature_limit_exceeded)) if esignature_limit_exceeded?
      return Result.error(error_message_for(:marked_auto_gen_document)) if !@skip_auto_gen_check && @item.auto_gen_document

      validation_result = validate_form_fields
      return Result.error(error_message_for(:mandatory_placeholders_not_resolved)) unless validation_result[:placeholders_resolved]
      return Result.error(error_message_for(:field_type_mismatch)) unless validation_result[:field_type_valid]

      Result.success
    end

    def error_message_for(error_code)
      i18n_key = ERROR_MESSAGES[error_code] || ERROR_MESSAGES[:unknown_error]
      name = (error_code == :fulfillment_settings_changed) ? @item.name : @item.document_template.try(:name)
      I18n.t(i18n_key, name: name)
    end

    private

    def esignature_limit_exceeded?
      @item.esign_document? &&
        @item.document_template.native_provider? &&
        !Metering::Helper.metering_method(:e_signature, :permitted?)
    end

    def validate_form_fields
      unless Account.current.esm_doc_list_view?
        return {
          placeholders_resolved: @item.all_mandatory_placeholders_resolved?(doc_template_props),
          field_type_valid: true
        }
      end
      requested_doc = @requested_item.requested_documents.active.unpublished.last
      validator = DocumentGenerator::Services::FormFieldValueValidator.validate(doc_template_props, @requested_item, requested_doc, @item.document_template.form.fields)
      {
        placeholders_resolved: !validator.errors.attribute_names.include?(:mandatory_field_missing),
        field_type_valid: !validator.errors.attribute_names.include?(:field_type_mismatch)
      }
    end

    def doc_template_props
      @doc_template_props ||= @resolved_props.try(:[], :doc_template_props) ||
        if Account.current&.esm_doc_list_view?
          resolve_placeholder_properties(@requested_item, @service_request, template_key: 'field_name')
        else
          resolve_placeholder_properties(@requested_item, @service_request)
        end
    end
  end
end
