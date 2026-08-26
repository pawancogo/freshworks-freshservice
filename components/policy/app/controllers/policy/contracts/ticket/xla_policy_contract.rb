# frozen_string_literal: true

module Policy
  module Contracts
    module Ticket
      class XlaPolicyContract < ::Policy::Contracts::BaseContract
        MAX_POLICIES_GLOBAL_WORKSPACE = 50
        MAX_POLICIES_LOCAL_WORKSPACE = 100
        XLA_PERMITTED_PARAMS = [{ escalations: {} }].deep_freeze
        # Modules for filter_component_source_data (condition builder: ticket + requester only).

        def module_type
          :ticket
        end

        def policy_type
          :xla_policy
        end

        def max_policies
          Workspace.current.global_workspace? ? MAX_POLICIES_GLOBAL_WORKSPACE : MAX_POLICIES_LOCAL_WORKSPACE
        end

        def scoper(workspace)
          workspace.ticket_xla_policies.not_deleted
        end

        def permitted_params
          base_permitted_params + XLA_PERMITTED_PARAMS
        end

        # The xla_common view can use policy.escalations without N+1 when policies are loaded with the contract’s includes.
        def associated_models
          super + [:escalation]
        end

        def policy_model_class
          ::Policy::Ticket::XlaPolicy
        end

        def validator_for(params)
          params_with_type = params.except(*CONTROL_PARAMS).merge(module_type: module_type)
          ::Policy::Policies::Ticket::XlaPolicy::Validation.new(params_with_type)
        end

        def delegator_for(policy, action:, workspace:, params: {})
          ::Policy::Ticket::XlaPolicyDelegator.new(policy, {
            scoper: scoper(workspace),
            action: action,
            module_type: module_type,
            policy_type: policy_type,
            max_policies: max_policies
          })
        end

        def blueprint
          ::Policy::Ticket::XlaPolicyBlueprint
        end

        def response_view
          :xla_common
        end

        def default_order
          { updated_at: :desc }
        end

        def required_feature_flag
          :itsm_ticket_xla_policy
        end

        def assign_policy_detail(policy, params)
          params[:action_data] = ::Policy::Policies::Ticket::XlaActionDataNormalizer.call(params[:action_data]) if params[:action_data].present?
          super(policy, params)
        end

        def assign_type_specific_attributes(policy, params)
          return unless params.key?(:escalations)

          esc = policy.escalation || policy.build_escalation(account_id: Account.current.id)
          esc.escalation_config = params[:escalations]
        end
      end
    end
  end
end
