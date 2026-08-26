# frozen_string_literal: true

module Policy
  class PoliciesController < ::Policy::ApplicationController
    # ──────────────────────────────────────────────────────────────
    # Unified Policies Controller
    #
    # One controller for ALL policy types. The contract (resolved
    # from the URL slug via PolicyContractResolver) supplies every
    # type-specific detail: scoper, permitted params, validator,
    # delegator, blueprint, model class, etc.
    #
    # Adding a new policy type requires ZERO controller changes —
    # just register a new contract in the resolver.
    # ──────────────────────────────────────────────────────────────
    DEEP_HASH_PARAMS = %i[condition_data action_data escalations].freeze

    skip_before_action :build_object, only: [:create]
    skip_before_action :load_object, :before_load_object, :after_load_object

    before_action :resolve_contract, :check_required_feature_flag
    before_action :set_policy, only: [:show, :update, :destroy, :toggle, :publish, :save_draft]

    def self.wrap_params
      [:policy, exclude: [:workspace_id, :policy_type, :version], format: [:json]]
    end

    wrap_parameters(*wrap_params)

    def index
      # compact may be at top level or under :policy when wrap_parameters wraps JSON query params
      compact = (params[:compact] || params.dig(:policy, :compact)).to_s == 'true'
      service = ::Policy::Policies::IndexService.new(
        workspace: current_workspace,
        params: filter_params,
        contract: @contract,
        compact: compact,
        order_by: @contract.default_order
      )
      service.call
      policies = service.response[:policies]
      total_entries = policies.size
      policies = paginate_items(policies) unless compact
      view = compact ? :list_compact : :common
      render_view(@contract.blueprint, policies, 200, { view: view, root: :policies, meta: { total_entries: total_entries } })
    end

    def show
      service = build_service(::Policy::Policies::ShowService, item: @policy)
      service.call
      render_view(@contract.blueprint, service.response, 200, { view: @contract.response_view, root: :policy, meta: service.meta })
    end

    def create
      service = build_service(::Policy::Policies::CreateService)
      context = {}
      run_pre_actions(:create, nil, context)
      if service.call
        run_post_actions(:create, service.response, context)
        render_success(service, 201)
      else
        render_custom_errors(service.response)
      end
    end

    def update
      service = build_service(::Policy::Policies::UpdateService, item: @policy)
      context = {}
      run_pre_actions(:update, @policy, context)
      if service.call
        run_post_actions(:update, service.response, context)
        render_success(service, 200)
      else
        render_custom_errors(service.response)
      end
    end

    def destroy
      service = ::Policy::Policies::DestroyService.new(item: @policy, contract: @contract, hard_delete: @contract.hard_delete?)
      context = {}
      run_pre_actions(:destroy, @policy, context)
      if service.call
        run_post_actions(:destroy, service.response, context)
        head :no_content
      else
        render_custom_errors(service.response)
      end
    end

    def reorder
      service = ::Policy::Policies::ReorderService.new(
        params: reorder_params, contract: @contract, workspace: current_workspace
      )
      if service.call
        head :no_content
      else
        render_custom_errors(service.response)
      end
    end

    def publish
      service = ::Policy::Policies::PublishService.new(
        item: @policy, params: permitted_params, contract: @contract, workspace: current_workspace
      )
      if service.call
        render_view(@contract.blueprint, service.response, 200, { view: :common, root: :policy })
      else
        render_custom_errors(service.response)
      end
    end

    def save_draft
      service = ::Policy::Policies::SaveDraftService.new(
        item: @policy, params: permitted_params, contract: @contract, workspace: current_workspace
      )
      if service.call
        render_view(@contract.blueprint, service.response, 200, { view: :common, root: :policy })
      else
        render_custom_errors(service.response)
      end
    end

    def toggle
      service = ::Policy::Policies::ToggleService.new(item: @policy, contract: @contract, workspace: current_workspace)
      if service.call
        render_success(service, 200)
      else
        render_custom_errors(service.response)
      end
    end

    private

    # Both risk-policies and xla-policies share this controller.
    # The base engine_url_for resolves to the first matching route,
    # producing incorrect Link headers. Use the actual request path.
    def engine_url_for
      "#{request.base_url}#{request.path}"
    end

    def admin_module
      true
    end

    def resource
      @resource = "policy/#{params[:policy_type].tr('-', '_')}".singularize.to_sym
    end

    def resolve_contract
      policy_type = params[:policy_type]
      @contract = ::Policy::Contracts::ContractResolver.resolve_from_policy_type(policy_type)
    rescue ::Policy::Contracts::UnknownPolicyType
      render_request_error(:resource_not_found, 404)
    end

    def check_required_feature_flag
      flag = @contract.required_feature_flag
      return if flag.nil? || current_account.send("#{flag}?")

      render_request_error(:resource_not_found, 404)
    end

    def set_policy
      @policy = @contract.scoper(current_workspace).find(params[:id])
    end

    def build_service(service_class, item: nil)
      permitted_param_hash = permitted_params
      service_class.new(
        item: item,
        params: permitted_param_hash,
        contract: @contract,
        options: {
          validator: @contract.validator_for(permitted_param_hash),
          delegator: delegator_class(item),
          workspace: current_workspace
        }
      )
    end

    def delegator_class(item)
      delegator = @contract.delegator_for(
        item || @contract.policy_model_class.new,
        action: action_name.to_sym,
        workspace: current_workspace,
        params: permitted_params
      )
      delegator.exclude_ids = exclude_ids_from_name_uniqueness(item)
      delegator
    end

    def exclude_ids_from_name_uniqueness(item)
      item ? [item.published_policy_id, item.draft_policy&.id].compact : []
    end

    def permitted_params
      return {} if params[:policy].blank?

      permitted = params[:policy].permit(*@contract.permitted_params)
      DEEP_HASH_PARAMS.each do |key|
        next if params[:policy][key].blank?

        value = params[:policy][key]
        permitted[key] = value.respond_to?(:permit!) ? value.permit! : value
      end
      permitted.to_h.with_indifferent_access
    end

    def current_workspace
      @current_workspace ||= Workspace.current
    end

    def render_success(service, status)
      render_view(@contract.blueprint, service.response, status, { view: @contract.response_view, root: :policy })
    end

    def reorder_params
      {
        reorderlist: params[:reorderlist].permit!.to_h,
        initial_items_position: params[:initial_items_position].permit!.to_h,
        reordered_items: params[:reordered_items]
      }
    end

    def run_pre_actions(action_name, item, context)
      context[:contract] = @contract
      context[:workspace] = current_workspace
      @contract.pre_actions(action_name).each do |action_handler|
        action_handler.call(item: item, context: context)
      end
    end

    def run_post_actions(action_name, item, context)
      @contract.post_actions(action_name).each do |action_handler|
        action_handler.call(item: item, context: context, action: action_name)
      end
    end

    def filter_params
      params.slice(:active, :search_term, :compact).to_h.with_indifferent_access
    end

    def validate_filter_params
      additional_fields = %i[workspace_id policy_type compact search_term active]
      super(additional_fields)
    end

    def feature_name
      ::Policy::Contracts::ContractResolver.feature_for(params[:policy_type])
    end
  end
end
