# frozen_string_literal: true

module Policy
  module Contracts
    class BaseContract
      ASSOCIATED_MODELS = %i[policy_detail draft_policy].freeze
      CONTROL_PARAMS = %i[policy_type save_as_draft published_policy_id].freeze
      BASE_PERMITTED_PARAMS = [
        :name, :description, :module_type, :active, :is_default,
        { condition_data: {}, action_data: {} }
      ].deep_freeze

      def module_type
        raise NotImplementedError, "#{self.class}#module_type"
      end

      def policy_type
        raise NotImplementedError, "#{self.class}#policy_type"
      end

      # --- scoping -------------------------------------------------

      # ActiveRecord scope for listing / finding policies of this type.
      # Must return an AR relation scoped to the current workspace.
      def scoper(workspace)
        raise NotImplementedError, "#{self.class}#scoper"
      end

      def associated_models
        ASSOCIATED_MODELS
      end

      # --- strong parameters ---------------------------------------

      # Allowed scalar + nested param keys for this policy type.
      # Subclasses append their own keys to the base set.
      def permitted_params
        base_permitted_params
      end

      # --- model class ---------------------------------------------

      # The concrete AR model class (e.g. Policy::Change::RiskPolicy).
      def policy_model_class
        raise NotImplementedError, "#{self.class}#policy_model_class"
      end

      # --- attribute assignment ------------------------------------

      # Build a new, unsaved policy record.
      def build_policy(params, workspace)
        policy = policy_model_class.new(
          module_type: module_type,
          policy_type: policy_type,
          status: :published,
          workspace_id: workspace.display_id,
          account_id: Account.current.id,
          created_by: User.current&.id,
          updated_by: User.current&.id
        )
        policy.build_policy_detail(account_id: Account.current.id)
        policy
      end

      # Assign common + type-specific attributes before save.
      def assign_attributes(policy, params)
        assign_base_attributes(policy, params)
        assign_policy_detail(policy, params)
        assign_type_specific_attributes(policy, params)
      end

      # --- validation / delegation ---------------------------------

      # Return a Validation object for the given params.
      def validator_for(params)
        ::Policy::Policies::BaseValidation.new(params.except(*CONTROL_PARAMS))
      end

      # Return a Delegator for the given policy + context.
      def delegator_for(policy, action:, workspace:, params: {})
        ::Policy::PolicyDelegator.new(policy, {
          scoper: scoper(workspace),
          action: action,
          module_type: module_type,
          policy_type: policy_type,
          max_policies: max_policies
        })
      end

      def blueprint
        ::Policy::PolicyBlueprint
      end

      def response_view
        :common
      end

      # Feature flag that must be enabled for this policy type to be accessible.
      # Override in subclasses to gate endpoints behind a temp feature flag.
      def required_feature_flag
        nil
      end

      def max_policies
        200
      end

      def hard_delete?
        false
      end

      # --- pre/post actions ----------------------------------------

      def pre_actions(_action_name)
        []
      end

      def post_actions(_action_name)
        []
      end

      # --- list-level filtering ------------------------------------

      def apply_filters(scope, params)
        scope = scope.where(active: params[:active].to_s.to_bool) unless params[:active].nil?
        scope = scope.where(is_default: params[:is_default].to_s.to_bool) unless params[:is_default].nil?
        scope
      end

      # --- list-level ordering -------------------------------------

      # Default ORDER BY for the index listing. Override in subclasses
      # to change per policy type. Must return a hash/string accepted by AR.
      def default_order
        { created_at: :desc }
      end

      private

      def base_permitted_params
        BASE_PERMITTED_PARAMS
      end

      def assign_base_attributes(policy, params)
        policy.assign_attributes(
          name: params[:name],
          description: params[:description],
          active: params.key?(:active) ? params[:active] : true,
          is_default: params.key?(:is_default) ? params[:is_default] : false
        )
      end

      def assign_policy_detail(policy, params)
        detail = policy.policy_detail || policy.build_policy_detail(account_id: Account.current.id)
        detail.condition_data = params[:condition_data] if params[:condition_data].present?
        detail.action_data = params[:action_data] if params[:action_data].present?
        policy.policy_detail = detail unless policy.policy_detail
      end

      # Override in subclasses for type-specific attribute assignment.
      def assign_type_specific_attributes(_policy, _params)
        # no-op by default
      end
    end
  end
end
