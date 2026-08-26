# frozen_string_literal: true

module Problem
  module Formserv
    class ComparisonRunner
      include ReconciliationLogger

      GLOBAL_FULL_FORM_STEPS = %i[
        form_present field_count field_ids field_attributes choices nested_fields
      ].freeze

      WORKSPACE_FULL_FORM_STEPS = %i[
        form_present field_count field_ids field_attributes choices nested_fields
        derived_fields
      ].freeze

      SINGLE_FIELD_STEPS = %i[
        form_present field_attributes choices nested_fields
      ].freeze

      STEP_CLASSES = {
        form_present: ComparisonSteps::FormPresent,
        field_count: ComparisonSteps::FieldCount,
        field_ids: ComparisonSteps::FieldIds,
        field_attributes: ComparisonSteps::FieldAttributes,
        choices: ComparisonSteps::Choices,
        nested_fields: ComparisonSteps::NestedFields,
        derived_fields: ComparisonSteps::DerivedFields
      }.freeze

      def initialize(log_context:)
        @log_context = log_context
      end

      def run(formserv_fields:, expected_fields:)
        scoped_formserv = scope_fields(formserv_fields)
        scoped_expected = scope_fields(expected_fields)
        steps = resolve_steps
        steps_passed = 0
        steps_failed = 0

        steps.each do |step_name|
          step_class = STEP_CLASSES[step_name]
          next unless step_class

          result = step_class.call(scoped_formserv, scoped_expected, @log_context)

          if result[:pass]
            steps_passed += 1
          else
            steps_failed += 1
            ReconciliationLogger.log_comparison_step(
              account_id: @log_context[:account_id],
              use_case: @log_context[:use_case],
              form_scope: @log_context[:form_scope],
              service_form_id: @log_context[:service_form_id],
              step: step_name.to_s,
              result: result
            )
          end
        end

        {
          steps_run: steps_passed + steps_failed,
          steps_passed: steps_passed,
          steps_failed: steps_failed,
          overall: steps_failed.zero? ? "pass" : "fail"
        }
      end

      private

      def single_field_mode?
        @log_context[:field_ids].present?
      end

      def target_field_ids
        @target_field_ids ||= @log_context[:field_ids].to_s.split(",").map(&:strip).to_set
      end

      def scope_fields(fields)
        return fields unless single_field_mode?

        fields.select do |f|
          id = f.respond_to?(:id) ? f.id : (f[:id] || f["id"])
          target_field_ids.include?(id.to_s)
        end
      end

      def resolve_steps
        return SINGLE_FIELD_STEPS if single_field_mode?

        (@log_context[:form_scope] == "workspace") ? WORKSPACE_FULL_FORM_STEPS : GLOBAL_FULL_FORM_STEPS
      end
    end
  end
end
