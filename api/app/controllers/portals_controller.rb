# frozen_string_literal: true
class PortalsController < ApiApplicationController
  include Portal::PortalsCommonMethods
  include Portal::PortalsValidationMethods
  include Portal::PortalsControllerMethods

  PERMITTED_PARAMS = [
    :name, :description, :department_id, :portal_url, :language, :workspace_display_ids,
    :ssl_enabled, :sso_enabled, :workspaces, :mapped_workspaces, :logo_delete, :fav_icon_delete,
    sso_options: {}, solution_category_ids: [],
    logo_attributes: {}, fav_icon_attributes: {},
    preferences: [:tab_color, :logo_link, :contact_info, :header_color, :bg_color, :theme_id, :classic_ui_enabled, :modern_tab_color, :apply_dew_color,
      { sso_redirect: [:id, :uri, :display_name] }
    ],
    configs: [:signup_link, :anonymous_tickets, :open_solutions,
              :auto_suggest_solutions, :portal_requester_search, :request_for_change,
              { change_request_group_ids: [] },  virtual_agent: {}],
    login_config: [:type, { configs: {} }],
    whitelisted_ip: [:enabled, :applies_only_to_agents, ip_ranges: [:start_ip, :end_ip]]
  ].freeze

  NOT_ALLOWED_PORTAL_PARAM_ATTRIBUTES = %i[
    workspace_display_ids
    workspaces
    mapped_workspaces
    whitelisted_ip
    logo_delete
    fav_icon_delete
  ].freeze

  skip_before_action :validate_filter_params, :load_object, :build_object
  before_action do |c|
    c.requires_temp_feature(:esm_multiple_portals_itsm) if [:create, :destroy, :clone].include?(action_name.to_sym)
  end
  before_action :validate_access_permission, only: [:create, :update, :destroy, :clone]
  before_action :validate_main_portal_deletion, only: [:destroy]
  before_action :validate_main_portal_configured_for_single_portal, only: [:destroy]
  before_action :portal_validation, only: [:create, :update]
  before_action :validate_no_orphan_workspaces, only: [:update, :destroy]
  before_action :validate_portal_limit, only: [:clone, :create]
  before_action :validate_single_portal_has_all_workspaces, only: [ :update]

  def index
    render_data portals_json
  end

  def show
    render_data portal_json
  end

  def workspaces
    render_data workspaces_json
  end

  def create
    handle_whitelisted_ip(new_portal)
    if new_portal.save
      assign_workspaces(new_portal)
      render_data portal_json(new_portal), status: :created
    else
      render_custom_errors(new_portal)
    end
  end

  def update
    handle_whitelisted_ip(portal)
    if portal.update(portal_attributes_from_params)
      handle_successful_update
    else
      render_custom_errors(portal)
    end
  end

  def handle_successful_update
    assign_workspaces
    clear_logo_and_fav_icon
    render_data portal_json
  end

  def clone
    cloned_portal = Portal::Services::Cloner.new(portal).call
    if cloned_portal.persisted?
      render_data portal_json(cloned_portal), status: :created
    else
      render_custom_errors(cloned_portal)
    end
  end

  def destroy
    if portal.destroy
      head :no_content
    else
      render_custom_errors(portal)
    end
  end

  private

  def portal_validation
    render_validation_errors unless validator.valid?
  end

  def feature_name
    return :multiple_portals_itsm if [:create, :destroy, :clone].include?(action_name.to_sym)
    nil
  end

  def portals_json
    WorkspaceStrategies::Helpers::Portal.fetch('portals_json', scoper: scoper, options: { query: params[:query], page: page, per_page: per_page })
  end

  def workspaces_json
    WorkspaceBlueprint.render_as_json(workspaces_list, view: :workspace_portal_view, root: :workspaces, meta: PaginationBlueprint.api_search(collection: workspaces_list))
  end

  def portal
    @_portal ||= scoper.find(params[:id])
    # NOTE: THIS is done to avoid confusion in portals_common_methods.
    @multiple_portal ||= @_portal
  end

  def new_portal
    @_new_portal ||= begin
                       portal = scoper.new(portal_attributes_from_params)
                       if portal.portal_url.blank?
                         portal.ssl_enabled = true
                         portal.portal_url = Portal::PortalUrl::Generator.new(portal).call
                       end
                       portal
                     end
  end

  def workspaces_list
    @_workspaces ||= portal.workspaces.with_notification_types(Itil::MultiplePortalsHelper::NOTIFICATION_TYPES).paginate(page: page, per_page: per_page)
  end

  def search_portals
    Portal::Search.new(params).call
  end

  def scoper
    return current_account.portals if params[:query].blank?
    # TODO: move to strategy for search backend
    search_portals
  end

  def portal_json(portal_obj = nil)
    portal_obj ||= portal
    PortalBlueprint.render_as_json(portal_obj, view: :private_api_view_itsm, root: :portal, meta: { current_ip: request.env['CLIENT_IP'], total_portals: Account.current.total_portals })
  end

  def validate_params
    params[:portal].permit(*PERMITTED_PARAMS)
  end

  def sanitize_params
    return if params[cname].blank?
    params_hash = params[cname]
    prepare_array_fields([:workspace_display_ids, :workspaces, :solution_category_ids])
    params_hash[:configs][:change_request_group_ids] = Array.wrap(params_hash[:configs][:change_request_group_ids]).reject(&:blank?) if params_hash.dig(:configs, :change_request_group_ids).present?
  end

  def validator
    @_validator ||= Portal::MultiplePortalValidator.new(params: portal_params, id: params[:id])
  end

  def portal_attributes_from_params
    @portal_param_attributes ||= portal_params
      .except(*NOT_ALLOWED_PORTAL_PARAM_ATTRIBUTES)
      .tap { |result| result.deep_merge!(default_configs) if result[:configs].blank? && default_configs.present? }
  end

  def default_configs
    WorkspaceStrategies::Helpers::Portal.fetch('default_portal_attributes', current_account, params)
  end

  def render_validation_errors
    render_custom_errors(validator, true)
  end

  def portal_params
    @_portal_params ||= begin
      portal_data = params.dig(:portal)
      return {} if portal_data.blank?

      portal_data.to_h.with_indifferent_access.tap do |result|
        # NOTE: This is done to avoid confusion in the MultiplePortalValidator.
        result[:workspaces] = result[:workspace_display_ids] || []
        # Preserve freshid_portal preference from existing portal during update
        preserve_freshid_portal_preference_in_params(result)
        # Sync virtual agent config during update
        sync_virtual_agent_config_in_params(result)
      end
    end
  end
  alias_method :attributes, :portal_params

  def preserve_freshid_portal_preference_in_params(result)
    return if params[:id].blank?
    return if portal.preferences&.dig(:freshid_portal).blank?
    return if result[:preferences].blank?

    result[:preferences][:freshid_portal] = portal.preferences[:freshid_portal]
  end

  def sync_virtual_agent_config_in_params(result)
    return if params[:id].blank?
    return unless result.dig(:configs, :virtual_agent).present? && va_controlled_rollout_permitted?
    result[:configs][:virtual_agent] = sync_virtual_agent_portal_config(result)
  end

  def assign_workspaces(portal_obj = nil)
    portal_obj ||= portal
    return unless Account.current.esm_multiple_portals_itsm?
    return unless portal_obj.persisted?
    workspace_ids = portal_params[:workspace_display_ids]
    normalized_ids = workspace_ids.present? ? workspace_ids.reject(&:blank?).map(&:to_i) : []
    final_workspace_ids = determine_workspace_mapping(normalized_ids)
    portal_obj.workspaces = final_workspace_ids if final_workspace_ids.present?
  end
end
