# frozen_string_literal: true

module Itil
  class ApiChangeTemplatesController < ApiApplicationController
    include Helpdesk::AccessibleElements
    include Itil::ApiChangeTemplateConstants

    around_replica_for(actions: %i[index])
    before_action :recent_template_ids, only: [:index]
    before_action :validate_search_params, :sanitize_search_params, only: [:search]
    before_action :check_visibility, only: [:show]

    def index
      super
      options = {
        view: :private_api_index,
        root: :change_templates,
        meta: { max_template_count: templates_count_from_cache(:change) }
      }
      render_view(Itil::ChangeTemplateBlueprint, @items, 200, options)
    end

    def search
      search_template
      render_view(Itil::ChangeTemplateBlueprint, @items, 200, view: :private_api_index, root: :change_templates)
    end

    def show
      build_show_response
      render '/response'
    end

    private

    def template_type
      Itil::FormTemplate::PARENT_TEMPLATES[:change]
    end

    def scoper
      current_account.change_templates
    end

    def load_objects
      @items = params[:template_ids] ? recent_templates : all_templates
    end

    def recent_template_ids
      @template_ids = params[:template_ids] ? ActiveSupport::JSON.decode(params[:template_ids]) : ''
    end

    def all_templates
        # New change form - will load all change templates without any query limit.
        # New change forms in side modals - will load change templates with default query limit.
        query_data = ['form_templates.template_type = ? and workspace_id IN (?)', template_type, accessible_ws]
        return fetch_templates(query: query_data, unescape_name: true) if fetch_all_data?
        fetch_templates(query: query_data, size: per_page, use_limit: true, unescape_name: true)
    end

    def recent_templates
      fetch_templates(query: ['form_templates.id IN (?) and template_type = ? and workspace_id IN (?)', @template_ids, template_type, accessible_ws], recent_ids: @template_ids, size: per_page, use_limit: true)
    end

    def search_template
      @items = fetch_templates(query: ['form_templates.name like ? and template_type = ? and workspace_id IN (?)', "%#{params[:q]}%", template_type, accessible_ws], size: per_page, use_limit: true)
    end

    def sanitize_search_params
      params[:q] = RailsFullSanitizer.sanitize(params[:q]) if params[:q]
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS)
      validation = Itil::ApiChangeTemplateValidation.new(params, nil, true)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def validate_url_params
      params.permit(*ApiConstants::DEFAULT_PARAMS, *INCLUDE_FIELD)
      return if params[:include].blank?
      @include_validation = ApiIncludeValidation.new(params, INCLUDE_OPTIONS)
      render_errors(@include_validation.errors, @include_validation.error_options) unless @include_validation.valid?
    end

    def validate_search_params
      params.permit(*SEARCH_FIELDS)
    end

    def feature_name
      :form_templates
    end

    def mod_name
      :change
    end

    def check_visibility
      access_denied unless @item.visible_to_me? || accessible_ws.include?(@item.workspace_id)
    end

    def build_show_response
      build_change_object
      change_template = Itil::ChangeTemplateBlueprint.render_as_hash(@item, view: :private_api_show)
      change_template.merge!(change_response)
      @response_data = { change_template: change_template }
    end

    def change_response
      change = ::Change::ChangeBlueprint.render_as_hash(@change, root: :template_data, view: :change_template_api, type_cast_num_to_str: ember_source?, ember_source: ember_or_native_mobile?)
      if params[:include]&.include?('planning_fields')
        planning_fields_hash = build_change_planning_fields
        change[:template_data][:planning_fields] = planning_fields_hash if planning_fields_hash.present?
      end
      change[:template_data][:attachments] = Helpdesk::AttachmentBlueprint.render_as_hash(@item.attachments, view: :public_api)
      if Account.current.itam_powered_from_device42?
        Itam::Services::Cmdb::ItilCiAttributesHelper.populate_itil_ci_attributes(change[:template_data], @item)
      else
        change[:template_data][:assets] = Asset::ConfigItemBlueprint.render_as_hash(@item.config_items.includes(:user), view: :private_api_associated_assets)
      end
      change[:template_data][:cloud_files] = Helpdesk::CloudFileBlueprint.render_as_hash(@item.cloud_files, view: :public_api)
      change
    end

    def build_change_object
      @change = current_account.itil_changes.new
      @change.build_custom_field
      @change.build_change_body
      @change.workspace_id = @item.workspace_id
      @change.change_field_values = @item.template_data
      @change.change_body.description_html = @item.data_description_html
    end

    def build_change_planning_fields
      planning_templates = @item.chn_planning_templates.includes(:attachments)
      return if planning_templates.blank?
      planning_templates.each_with_object({}) do |pln_tmp, planning_fields_hash|
        default_planning = Itil::ChangeConstants::ANALYSIS_LIST.include?(pln_tmp.name.to_sym)
        planning_field_name = default_planning ? pln_tmp.name : pln_tmp.field_display_name
        planning_hash = {}
        planning_hash[planning_field_name] = {
            description: pln_tmp.data_description_html,
            attachments: Helpdesk::AttachmentBlueprint.render_as_hash(pln_tmp.attachments, view: :public_api)
        }
        if default_planning
          planning_fields_hash.merge!(planning_hash)
        else
          planning_fields_hash[:custom_fields] ||= {}
          planning_fields_hash[:custom_fields].merge!(planning_hash)
        end
      end
    end

    def accessible_ws
      @accessible_ws ||= current_user.user_workspace_display_ids_for_privileges([:create_changes, :manage_change_templates])
    end

    def fetch_all_data?
      params[:use_limit].eql?('false')
    end
  end
end
