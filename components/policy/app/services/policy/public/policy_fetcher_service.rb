# frozen_string_literal: true

module Policy
  module Public
    class PolicyFetcherService
      attr_reader :policy_id, :module_type, :policy_type

      def initialize(policy_id:, module_type:, policy_type:)
        @policy_id = policy_id
        @module_type = module_type
        @policy_type = policy_type
      end

      def call
        contract = resolve_contract
        return {} unless contract

        policy = contract.policy_model_class
                          .includes(*contract.associated_models)
                          .find_by(id: policy_id, account_id: Account.current.id)
        return {} unless policy

        contract.blueprint.render_as_hash(
          policy,
          view: contract.response_view,
          normalize_action_data: false
        )
      end

      private

      def resolve_contract
        ::Policy::Contracts::ContractResolver.resolve(module_type, policy_type)
      rescue ::Policy::Contracts::UnknownPolicyType
        nil
      end
    end
  end
end
