# frozen_string_literal: true

module Policy
  module Contracts
    class ContractResolver
      REGISTRY = {
        [:change, :risk_policy] => ::Policy::Contracts::Change::RiskPolicyContract,
        [:ticket, :xla_policy] => ::Policy::Contracts::Ticket::XlaPolicyContract
        # [:change, :sla_policy]   => ::Policy::Change::SlaPolicyContract,
        # [:ticket, :ola_policy]   => ::Policy::Ticket::OlaPolicyContract,
      }.deep_freeze

      class << self
        def resolve(module_type, policy_type)
          key = [module_type.to_sym, policy_type.to_sym]
          contract_class = REGISTRY[key]
          raise UnknownPolicyType, "No contract registered for #{key.inspect}" unless contract_class
          contract_class.new
        end

        # Resolve from URL slug (e.g. "risk-policies", "xla-policies").
        def resolve_from_policy_type(policy_type)
          mapping = policy_type_registry[policy_type.to_s]
          raise UnknownPolicyType, "No contract for policy_type '#{policy_type}'" unless mapping
          resolve(*mapping)
        end

        def feature_for(policy_type)
          feature_registry[policy_type.to_s]
        end

        private

        def policy_type_registry
          @policy_type_registry ||= {
            'risk-policies' => [:change, :risk_policy],
            'xla-policies' => [:ticket, :xla_policy]
          }.freeze
        end

        def feature_registry
          {
            'risk-policies' => :itil_modules
          }.freeze
        end
      end
    end
  end
end
