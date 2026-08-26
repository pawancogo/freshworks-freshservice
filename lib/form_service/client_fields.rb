# frozen_string_literal: true

module FormService
  module ClientFields
    extend self

    FIELD_TYPE_TO_FORMSERV_TYPE_MAP = Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.each_with_object({}) { |i, result| result[i[0]] = i[2] }.deep_freeze

    def get_default_fields
      [
        build_client_form_fields,
        build_email_domain_fields,
        build_primary_contact_fields,
      ].compact
    end

    private

    def build_client_form_fields
      state_choices = [
        { id: '1', value: 'Active', position: 1 },
        { id: '3', value: 'Inactive', position: 2 }
      ]
      fields = [
        build_field('itil.workspace.form_fields.client_form_fields.label.name', 'name', 'name', 'itil.workspace.form_fields.client_form_fields.placeholder.name', :custom_text, true, true, 1),
        build_field('itil.workspace.form_fields.client_form_fields.label.state', 'state', 'state', '', :custom_dropdown, true, true, 2, choices: state_choices),
        build_field('itil.workspace.form_fields.client_form_fields.label.description', 'description', 'description', 'itil.workspace.form_fields.client_form_fields.placeholder.description', :custom_paragraph, true, false, 3)
      ]
      build_field('itil.workspace.form_fields.client_form_fields.label.section', 'client_form_fields', 'empty', '', :custom_section, true, false, 1, fields: fields)
    end

    def build_email_domain_fields
      field_options = {
        multiple: true, createable: true, allowCreateOnBlur: true, allowClear: true
      }
      fields = [
        build_field('itil.workspace.form_fields.email_domain.label.domain', 'email_domain', 'empty', 'itil.workspace.form_fields.email_domain.placeholder.domain', :custom_auto_complete, true, false, 1, field_options: field_options),
        build_field('itil.workspace.form_fields.email_domain.label.portal', 'portal', 'empty', '', :custom_auto_complete, true, false, 2)
      ]
      build_field('itil.workspace.form_fields.email_domain.label.section', 'email_domains', 'empty', 'itil.workspace.email_domain.placeholder.section', :custom_section, true, false, 2, fields: fields)
    end

    def build_primary_contact_fields
      fields = [
        build_field('itil.workspace.form_fields.primary_contact.label.first_name', 'p_c_first_name', 'empty', '', :custom_text, true, true, 1),
        build_field('itil.workspace.form_fields.primary_contact.label.last_name', 'p_c_last_name', 'empty', '', :custom_text, true, true, 2),
        build_field('itil.workspace.form_fields.primary_contact.label.email', 'p_c_email', 'empty', '', :custom_text, true, true, 3),
        build_field('itil.workspace.form_fields.primary_contact.label.phone', 'p_c_phone', 'empty', '', :custom_phone_number, true, false, 4)
      ]
      build_field('itil.workspace.form_fields.primary_contact.label.section', 'primary_contact', 'empty', '', :custom_section, true, false, 3, fields: fields)
    end

    def build_field(label, name, column_name, placeholder, field_type, default, required, position, options = {})
      {
        label: label.freeze,
        name: name.freeze,
        column_name: column_name,
        placeholder: placeholder.freeze,
        type: FIELD_TYPE_TO_FORMSERV_TYPE_MAP[field_type],
        default: default,
        required: required,
        custom: false,
        editable: false,
        position: position,
        deleted: false,
        visible: true,
        choices: options[:choices] || [],
        field_options: options[:field_options],
        fields: options[:fields] || []
      }.compact
    end
  end
end
