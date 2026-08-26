# frozen_string_literal: true

module ItilBusinessRule
  module Services
    class BusinessRulesFinder
      include ItilBusinessRule::Utils::FormFlagsHelper

      attr_reader :account

      def initialize(account: ::Account.current)
        @account = account
      end

      def rules_exist?(rule_filter)
        return false if rule_filter.empty?

        query = build_rules_query(rule_filter)
        @account.business_rules.where(query).exists?
      end

      def fetch_rules(rule_filter)
        return [] if rule_filter.empty?

        query = build_rules_query(rule_filter)
        result = @account.business_rules.where(query)
        result = apply_form_flags(result, rule_filter, ItilBusinessRule::Constants::MODULE_TYPE[rule_filter[:module_type]])
        result
      end

      private

      def build_rules_query(rule_filter)
        query_string = "(module_type = ?) and (form_type = ? or form_type = ?) and (user_type = ? or user_type = ?) and (rule_type in (?) ) and state = ?"

        query_placeholder_values = [
          ::ItilBusinessRule::Constants::MODULE_TYPE[rule_filter[:module_type]],
          ::ItilBusinessRule::Constants::FORM_TYPE[rule_filter[:form_type]],
          ::ItilBusinessRule::Constants::FORM_TYPE[:both],
          ::ItilBusinessRule::Constants::USER_TYPE[rule_filter[:user_type]],
          ::ItilBusinessRule::Constants::USER_TYPE[:both],
          ::ItilBusinessRule::Constants::RULE_FILTER[rule_filter[:rule_type] || :both],
          ::ItilBusinessRule::Constants::STATE[:active]
        ]

        if rule_filter[:workspace_id]
          query_string = "#{query_string} and (workspace_id in (?) )"
          query_placeholder_values << rule_filter[:workspace_id]
        end

        query_placeholder_values.unshift(query_string)
      end
    end
  end
end
