# frozen_string_literal: true

module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigImport
        class ChangeRiskSandboxConditionsResolver
          def initialize(context)
            @context = context
          end

          def call(condition)
            previous_evaluate_on = read_evaluate_on
            prepare_change_risk_condition_leaf!(condition)
            apply_evaluate_on_from!(condition)
            conditions_resolver.call(condition)
            context.resolve_custom_object_data_source_in_condition(condition)
            condition
          ensure
            restore_evaluate_on!(previous_evaluate_on)
          end

          private

          attr_reader :context

          def prepare_change_risk_condition_leaf!(condition)
            return unless condition.is_a?(Hash)

            condition.replace(condition.deep_symbolize_keys)
            v = condition[:value]
            condition[:value] = v.dup if v.is_a?(Array)
          end

          def conditions_resolver
            ::ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver.new(context)
          end

          def read_evaluate_on
            context.evaluate_on if context.respond_to?(:evaluate_on)
          end

          def apply_evaluate_on_from!(condition)
            return unless context.respond_to?(:evaluate_on=)

            eo = condition[:evaluate_on] || condition['evaluate_on']
            context.evaluate_on = eo.to_sym if eo.present?
          end

          def restore_evaluate_on!(previous)
            return unless context.respond_to?(:evaluate_on=)

            context.evaluate_on = previous
          end
        end
      end
    end
  end
end
