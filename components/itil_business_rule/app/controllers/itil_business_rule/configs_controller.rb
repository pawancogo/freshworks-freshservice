# frozen_string_literal: true
module ItilBusinessRule
  class ConfigsController < ItilBusinessRule::ApplicationController
    include DefaultLocaleConcern

    before_action { |c| c.requires_temp_feature(:itsm_problem_business_rule) }
    before_action :validate_filter_params, only: [:executor_configs, :index]
    before_action :module_type_validation, only: [:index, :filter_component_source_data, :create, :show, :update, :destroy, :reorder, :update_state, :executor_configs]
    skip_before_action :load_object, only: [:filter_component_source_data, :show, :update, :destroy, :reorder, :update_state, :executor_configs]
    skip_before_action :check_privilege, only: [:executor_configs]
    skip_before_action :build_object, only: [:create]

    def index
      items = ItilBusinessRule::ListBusinessRulesService.new(current_module: params[:module_type], ws_context: false).scoper_by_position
      render_business_rule_json(item: items, view_name: :private_api_index)
    end

    def executor_configs
      result = ItilBusinessRule::ExecutorConfigsService.call(params: params, action: :executor_configs)
      render_br_response(result, root_name: nil, view_name: :executor_configs)
    end

    def filter_component_source_data
      result = Shared::Services::FilterComponentService.call(modules: params[:modules], main_module: params[:module_type])
      render_data(result)
    end

    def create
      result = ItilBusinessRule::ConfigsSaveService.call(params: params[cname], action: :create)
      render_br_response(result)
    end

    def show
      result = ItilBusinessRule::ConfigShowService.call(config_id: params[:id], current_module: params[:module_type])
      render_business_rule_json(item: result[:item], view_name: :public_api_show, meta_info: result[:meta_info])
    end

    def update
      result = ItilBusinessRule::ConfigsSaveService.call(config_id: params[:id], params: params[cname], action: :update)
      render_br_response(result)
    end

    def update_state
      result = ItilBusinessRule::ConfigsSaveService.call(config_id: params[:id], params: params, action: :toggle_state)
      render_br_response(result)
    end

    def reorder
      ItilBusinessRule::ReorderBusinessRulesService.new(new_positions: params[:reorderlist], current_module: params[:module_type]).call
      @response_data = { success: true, message: 'update_success' }
      render '/response'
    end

    def destroy
      default_scoper = ItilBusinessRule::ListBusinessRulesService.new(current_module: params[:module_type], ws_context: true).default_scoper
      @item = default_scoper.find_by(id: params[:id])
      super
    end

    private

    def admin_module
      true
    end

    def validate_filter_params
      super(%w(module_type workspace_id)) if action_name == 'index'
      super(%w(module_type workspace_id user_type form_type module_id filter_by_move_form_action filter_by_default_form_action cf_name_prefix)) if action_name == 'executor_configs'
    end

    def render_business_rule_json(item:, view_name:, root_name: :business_rule, status: 200, meta_info: nil)
      render_view(ItilBusinessRule::ConfigBlueprint, item, status, blueprint_options(view_name: view_name, root_name: root_name, meta_info: meta_info))
    end

    def accessible_permit_keys
      ItilBusinessRule::Constants::PARAMS_TO_PERMIT
    end

    def feature_name
      :business_rules
    end

    def module_type_validation
      render_errors({ module_type: 'Invalid value'}) unless ItilBusinessRule::Constants::MODULE_TYPE.key?(params[:module_type].to_sym)
    end

    def render_br_response(result, root_name: :business_rule, view_name: :public_api_show)
      if result[:success]
        render_business_rule_json(item: result[:item], root_name: root_name, view_name: view_name)
      else
        render_custom_errors(result[:item], true)
      end
    end
  end
end
