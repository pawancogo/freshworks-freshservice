# frozen_string_literal: true

module DynamicUi
  class PreferencesController < DynamicUi::ApplicationController
    include DynamicUi::LnbConstants

    before_action :validate_module_type
    before_action { |c| c.requires_temp_feature(FEATURE_MAP[module_type_name]) }

    skip_before_action :load_object, :build_object

    # GET /api/_/dynamic_ui/preferences/:module_type
    def show
      render_response
    end

    # PUT /api/_/dynamic_ui/preferences/:module_type
    def update
      pref = scoper.find_or_initialize_by(config_id: current_module_type_id)
      pref.config = params[cname]
      pref.save ? render_response : render_custom_errors(pref)
    end

    # DELETE /api/_/dynamic_ui/preferences/:module_type
    def destroy
      scoper.where(config_id: current_module_type_id).destroy_all
      render_response
    end

    private

    def module_type_name
      @module_type_name ||= params[:module_type]
    end

    def scoper
      current_agent.agent_configs
    end

    def current_agent
      current_user.agent
    end

    def current_module_type_id
      @current_module_type_id ||= AgentConfig.config_ids[module_type_name]
    end

    def permit_params
      params[cname] = params[cname].permit(*PREFERENCES_PERMITTABLE_KEYS)
    end

    def validate_params
      validation = DynamicUi::PreferenceValidation.new(params[cname], module_type_name)
      render_errors(validation.errors, validation.error_options) && return unless validation.valid?
    end

    def build_merge_result
      config = DynamicUi::WidgetConfig::MODULE_MAP[module_type_name]
      raw_prefs = current_agent.module_preferences_from_cache
      saved_prefs = raw_prefs[module_type_name]

      DynamicUi::MergeService.new(
        config: config,
        saved_prefs: saved_prefs,
        user: current_user,
        account: current_account,
        module_type: module_type_name
      ).call
    end

    def validate_module_type
      return if current_module_type_id

      render_request_error(:invalid_module_type, 400)
    end

    def render_response
      render_data({ widgets: build_merge_result })
    end

    # Can be removed after ERM GA is done.
    FEATURE_MAP = {
      'lnb' => :emb_lnb_customisation
    }.freeze

    def self.wrap_params
      [:preference, include: PREFERENCES_PERMITTABLE_KEYS, format: [:json]]
    end

    wrap_parameters(*wrap_params)
  end
end
