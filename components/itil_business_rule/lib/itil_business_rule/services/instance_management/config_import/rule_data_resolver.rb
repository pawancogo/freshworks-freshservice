# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigImport
        class RuleDataResolver
          def initialize(context,
                         action_resolver_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver,
                         condition_resolver_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver)
            @context = context
            @action_resolver_cls = action_resolver_cls
            @condition_resolver_cls = condition_resolver_cls
          end

          def call(result_hash)
            resolve_actions(result_hash)
            resolve_conditions(result_hash)
            result_hash
          end

          private

          attr_reader :context, :action_resolver_cls, :condition_resolver_cls

          def resolve_actions(result_hash)
            actions = result_hash.dig(:rule_data, :action_data, :action)
            return result_hash if actions.blank?

            actions.each do |action|
              action_resolver.call(action)
            end

            result_hash[:rule_data][:action_data][:action] = actions
          end

          def resolve_conditions(result_hash)
            condition_data = result_hash.dig(:rule_data, :condition_data, :all) || result_hash.dig(:rule_data, :condition_data, :any)
            return result_hash if condition_data.blank?

            condition_data.each do |condition|
              condition_resolver.call(condition)
            end

            result_hash
          end

          def action_resolver
            @_action_resolver ||= action_resolver_cls.new(context)
          end

          def condition_resolver
            @_condition_resolver ||= condition_resolver_cls.new(context)
          end
        end
      end
    end
  end
end
