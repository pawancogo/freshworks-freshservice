# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigExport
        class RuleDataTransformer
          def initialize(context,
                         action_transformer_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer,
                         condition_transformer_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer)
            @context = context
            @action_transformer_cls = action_transformer_cls
            @condition_transformer_cls = condition_transformer_cls
          end

          def call(result_hash)
            result_hash[:rule_data] = context.business_rule.rule_data.deep_symbolize_keys!
            transform_actions(result_hash)
            transform_conditions(result_hash)
            result_hash
          end

          private

          attr_reader :context, :action_transformer_cls, :condition_transformer_cls

          def transform_actions(result_hash)
            actions = result_hash.dig(:rule_data, :action_data, :action)
            return result_hash if actions.blank?

            actions.each do |action|
              action_transformer.call(action)
            end

            result_hash[:rule_data][:action_data][:action] = actions
          end

          def transform_conditions(result_hash)
            condition_data = result_hash.dig(:rule_data, :condition_data, :all) || result_hash.dig(:rule_data, :condition_data, :any)
            return result_hash if condition_data.blank?

            condition_data.each do |condition|
              condition_transformer.call(condition)
            end

            result_hash
          end

          def action_transformer
            @_action_transformer ||= action_transformer_cls.new(context)
          end

          def condition_transformer
            @_condition_transformer ||= condition_transformer_cls.new(context)
          end
        end
      end
    end
  end
end
