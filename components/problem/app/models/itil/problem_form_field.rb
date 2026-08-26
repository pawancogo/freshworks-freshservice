# frozen_string_literal: true
module Itil
  class ProblemFormField
    extend Inherits::Field
    include ::Formserv::CentralService

    inherits_field field_choice_class: 'Itil::ProblemFormFieldChoice',
      form_id: 'service_form_id'

    ATTRIBUTES_TO_SANITIZE = %i[name label description].freeze

    include ::Itil::FormFields::FieldCallbacks
    include ::Formserv::FormFieldOverridableMethods
    include ::Formserv::FormField
    include ::InstanceManagement::ConfigurationConcern
    include ::FormFieldConcerns::FieldConfiguration
    include ::Itil::FormFields::FormFieldConcernOverrides
    # need to see how to include this into our module
    # include Field::ItilField::Constants::ProblemFieldConstants

    delegate :workspace_id, to: :parent_form, allow_nil: true
    delegate :global_field?, to: :parent_form, allow_nil: true

    # should move to common class/concern and used in all fields of tpcr
    attr_reader :parent_form

    def required_for_closure
      parsed_field_options.dig('meta', 'required_for_closure') || false
    end

    def description
      parsed_field_options['description']
    end

    def description=(value)
      field_options['description'] = value
    end

    def field_type
      parsed_field_options['field_type'].try(:to_sym)
    end

    def dependent
      !!parsed_field_options['dependent']
    end

    def created_by
      parsed_field_options['created_by']
    end

    def updated_by
      parsed_field_options['updated_by']
    end

    def parsed_field_options
      parsed_options = field_options.dup
      parsed_options[:meta] = JSON.parse(field_options[:meta], symbolize_names: true) if field_options[:meta].present?
      parsed_options
    end

    def second_level_field
      fields.first
    end

    def third_level_field
      level2_field = second_level_field
      level2_field.fields.first if level2_field
    end

    def global_field?
      workspace_id == ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
    end

    def nested_field?
      dependent? && field_type == :nested_field
    end

    def custom_dropdown_field?
      field_type.to_sym == :custom_dropdown
    end

    def custom_date_field?
      field_type.to_sym == :custom_date
    end

    def dropdown_or_nested_field?
      nested_field? || custom_dropdown_field?
    end

    def wlm_field?
      ::Ticket::ApiTicketConstants::WORKLOAD_MANAGEMENT_FIELDS.include?(name)
    end

    private

    def format_api_name
      formatted_value = Import::CustomField::PREFIX_KEY_FIELDS.key?(field_type) ? "#{Import::CustomField::PREFIX_KEY_FIELDS[field_type]}#{label}" : label
      trim_api_name(formatted_value, length: 50)
    end

    def attributes_to_sanitize
      ATTRIBUTES_TO_SANITIZE
    end

    def ar_module_type
      'Itil::ProblemField'
    end
  end
end
