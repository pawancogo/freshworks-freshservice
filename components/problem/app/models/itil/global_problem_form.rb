# frozen_string_literal: true
module Itil
  class GlobalProblemForm < ServiceForm
    include ::FormFieldConcerns::FormConfiguration
    include ::FormService::FormAccess::BaseGlobalForm
    # need to understand why this is added by john and see the methods in the "global_problem_form" branch and see if we can
    # remove this include or move the functions to common class/place and replace it with proper design
    # include ::Formserv::ItilFormFieldCentralMethods

    PROBLEM_FORM_FIELD_CLASS = 'Itil::ProblemFormField'
    PROBLEM_FORM_FORM_ID = 'service_form_id'

    acts_as_form field_class: PROBLEM_FORM_FIELD_CLASS,
                 form_id: PROBLEM_FORM_FORM_ID,
                 legacy_field_types_support: true

    CUSTOM_FIELDS_SUPPORTED = [
     :custom_text,
     :custom_paragraph,
     :custom_dropdown,
     :custom_number,
     :custom_checkbox,
     :custom_decimal,
     :custom_url,
     :custom_date
    ].freeze

    CUSTOM_DB_COLUMNS = {
     # we are disabling this as varchar_255 is actual config required by formserv and cannot be changed
     # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
     varchar_255: { column_name: 'gf_string_',   column_limits: 30 },
     integer_11:  { column_name: 'gf_long_',     column_limits: 10 },
     date_time:   { column_name: 'gf_datetime_', column_limits: 10 },
     date:        { column_name: 'gf_datetime_', column_limits: 10 },
     tiny_int_1:  { column_name: 'gf_boolean_',  column_limits: 5 },
     text:        { column_name: 'gf_text_',     column_limits: 10 },
     decimal:     { column_name: 'gf_decimal_',  column_limits: 10 },
     bigint:      { column_name: 'gf_bigint_',   column_limits: 10 }
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    }.freeze

    private

    # need to constantize these strings? and why this is needed in the first place
    def config_field_module_type
      :ProblemFieldConfiguration
    end
  end
end
