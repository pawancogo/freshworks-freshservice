# frozen_string_literal: true
module Itil
  class WorkspaceProblemForm < ServiceForm
    include ::FormFieldConcerns::FormConfiguration
    # include ::Formserv::ItilFormFieldCentralMethods

    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id

    WORKSPACE_SCOPE = 'workspace'.freeze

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

    # Use same column structure as global forms
    # Todo: need to understand what are the prefixes here
    CUSTOM_DB_COLUMNS = {
     # we are disabling this as varchar_255 is actual config required by formserv and cannot be changed
     # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
     varchar_255: { column_name: 'string_pr_',   column_limits: 30 },
     integer_11:  { column_name: 'long_pr_',     column_limits: 10 },
     date_time:   { column_name: 'datetime_pr_', column_limits: 10 },
     date:        { column_name: 'datetime_pr_', column_limits: 10 },
     tiny_int_1:  { column_name: 'boolean_pr_',  column_limits: 5 },
     text:        { column_name: 'text_pr_',     column_limits: 10 },
     decimal:     { column_name: 'decimal_pr_',  column_limits: 10 },
     bigint:      { column_name: 'bigint_pr_',   column_limits: 10 }
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    }.freeze

    PROBLEM_FORM_FIELD_CLASS = 'Itil::ProblemFormField'
    PROBLEM_FORM_FORM_ID = 'service_form_id'

    acts_as_form field_class: PROBLEM_FORM_FIELD_CLASS,
                 form_id: PROBLEM_FORM_FORM_ID,
                 legacy_field_types_support: true

    validates :workspace_id, presence: true
    validates :name, uniqueness: { scope: [:account_id, :workspace_id, :module_id] }

    def module_id
      ::FormService::Constants::FORM_MODULES[:local_workspace_problem_form]
    end

    def global_field?
      false
    end

    def workspace_id
      read_attribute(:workspace_id) || Workspace.current&.display_id
    end

    def blueprint
      Itil::CustomFormFieldBlueprint
    end

    private

    def config_field_module_type
      :ProblemFieldConfiguration
    end
  end
end
