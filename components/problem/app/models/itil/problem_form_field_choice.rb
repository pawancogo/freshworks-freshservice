# frozen_string_literal: true
module Itil
  class ProblemFormFieldChoice
    # include Concerns::Formserv::FormFieldChoiceOverridableMethods
    # include LookupFields::Constants

    include ::Formserv::FormFieldChoice

    extend Stores::FieldChoice
    stores_field_choice
    # include ::Formserv::CentralService
    include ::FormFieldConcerns::FieldChoiceConfiguration

    attr_accessor :central_changes, :central_v2_operation

    # central_publishable central_target: :catalog_item_picklist_value, blueprint: Itil::PicklistValueBlueprint, formserv: true

    # after_delete :push_to_central, if: :field_id

    def display_id
      choice_options['display_id'].to_i
    end

    def created_at
      choice_options['created_at']
    end

    def updated_at
      choice_options['updated_at']
    end

    def picklist_values
      # This needs to replaces with correct form instead of global_problem_form. need to how to use workspace form or global form her properly
      child_fields = Account.current.global_problem_form.fields.find { |field| field.id.eql?(field_id) }.fields
      return [] if child_fields.blank?

      child_fields[0].choices
    end
  end
end
