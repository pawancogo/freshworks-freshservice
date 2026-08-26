# frozen_string_literal: true
module IntelligentAssignment
  class PoliciesController < IntelligentAssignment::ApplicationController
    skip_before_action :load_object, only: [:filter_component_source_data, :preview, :reorder_policies]

    around_replica_for(actions: %i(index show filter_component_source_data preview))

    def index
      policies = params[:active] ? scoper.active : scoper.all_policies
      load_objects(policies)
      render_response(true, item: @items, error_obj: nil, options: {meta: {total_entries: policies.size}})
    end

    def show
      render_response(policy.call, options: {meta: policy.call})
    end

    def create
      render_response(policy.call, 201)
    end

    def update
      render_response(policy.call)
    end

    def toggle
      render_response(policy.call)
    end

    def preview
      build_object
      params[cname][:ticket_id] = params[:ticket_id]
      policy.call ? render_data(policy.response) : render_response(false)
    end

    def filter_component_source_data
      move_to_cname
      policy.call ? render_data(policy.response) : render_response(false)
    end

    def reorder_policies
      policy.call ? head(:no_content) : render_response(false)
    end

    private

    def move_to_cname
      params[cname] = {modules: params[:modules]}
    end

    def policy
      @_policy ||= "IntelligentAssignment::Policies::#{action.to_s.camelcase}".constantize.new(item: @item, params: params[cname], options: {
        validator: validator_for_action,
        delegator: IntelligentAssignment::PolicyDelegator.new(@item, { scoper: scoper, action: action, params: params[cname]}),
        scoper: scoper
      })
    end

    def validator_for_action
      if action == :reorder_policies
        ReorderUtilityValidation.new(params[cname], nil, false, params[cname][:reordered_items].present?)
      else
        IntelligentAssignment::PolicyValidation.new(params[cname])
      end
    end

    def scoper
      Workspace.current.assignment_policies
    end

    def render_response(success, status = 200, view: :common, item: @item, error_obj: policy ,  options: {})
      if success
        render_view(IntelligentAssignment::PolicyBlueprint, item, status, { view: view, root: controller_name}.merge(options))
      else
        render_custom_errors(error_obj.response, error_obj.error)
      end
    end

    def accessible_permit_keys
      IntelligentAssignment::Public::Constants::ACCESSIBLE_FIELDS
    end

    def feature_name
      [:route_iq]
    end

    def admin_module
      true
    end

    def load_object
      @item = scoper.find_by(id: params[:id])
      render_request_error(:invalid_id, :not_found, id: params[:id]) unless @item
    end

    def validate_filter_params
      additional_fields = %i[workspace_id active]
      super(additional_fields)
    end
  end
end
