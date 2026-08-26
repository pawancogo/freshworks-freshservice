# frozen_string_literal: true
module Offboarding
  class RequestValidation < ApiValidation
    CHECK_PARAMS_SET_FIELDS = ['ofb_fields'].freeze
    attr_reader :requester_email, :ofb_fields
    validates :ofb_fields, form_field: { ofb_fields: {
      validatable_custom_fields: proc { Account.current.employee_offboarding_form.actor_form&.active_fields },
      required_attribute: :required,
      ignore_string: :allow_string_param,
      field_options: :field_options,
      lookup_source_attribute_mapping: FormService::EmpOnboardingConstants::LOOKUP_SOURCE_ATTRIBUTE_MAPPING,
      dynamic_section_enabled: proc { true }
      }
    }

    validate :invalid_section_fields

    def initialize(request_params)
      super(request_params)
    end

    def invalid_section_fields
      section_fields = Account.current.employee_offboarding_form.actor_form&.active_fields.select(&:has_section?)
      available_section_fields = section_fields.select { |section| ofb_fields.key?(section.name) }
      available_section_fields.each do |section_field|
        validate_section_field(section_field)
      end
    end

    def validate_section_field(section_field)
      section_info = JSON.parse(section_field.field_options['section_info'])
      section_mapping = section_field.fields.index_by(&:id).transform_values(&:name)
      message_options = { field: section_field.name, value: ofb_fields[section_field.name] }
      section_info.each do |section|
        next if section['sectionChoices'].include?(ofb_fields[section_field.name])
        section['sectionFields'].each do |sub_section_field|
          field_name = section_mapping[sub_section_field]
          errors.add(field_name, I18n.t('activerecord.errors.messages.section_field_absence_check_error', message_options)) if value?(field_name)
        end
      end
    end

    def value?(field_name)
      ofb_fields.key?(field_name) && !ofb_fields[field_name].nil?
    end
  end
end
