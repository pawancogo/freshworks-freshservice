class Itil::MultiplePortalsController < Admin::AdminController
  SSO_REDIRECT_ACTIONS = [:create, :update]
  before_action :extract_virtual_agent_params, only: [:update_settings], if: :va_controlled_rollout_permitted?
  before_action :feature_check, except: [:index, :update_settings, :launch_to_everyone]
  before_action :load_other_objects, only: [:new, :edit, :update]
  before_action :parse_sso_default_params, only: SSO_REDIRECT_ACTIONS
  before_action :set_freshid_v2_migration_params, only: :edit, if: :freshid_v2_sso_migration?
  before_action :msp_client_portal_delete, only: [:destroy]
  before_action :check_va_permission, only: [:launch_to_everyone]
  before_action_for_account :validate_main_portal_launch, only: [:launch_to_everyone], if: -> { Account.current.multiple_portals_itsm_enabled? && !account_has_single_portal? }, mode: :itsm
  after_action_for_account :save_onboarding_progress, only: [:create, :update], if: -> { can_save_progress? }, mode: :msp
  include ModelControllerMethods
  include GettingStarted::AccountOnboardingConcern
  include FreddyConfigs

  include FDPasswordPolicy::Constants
  include Freshid::ControllerMethods
  include GlobalOnlyModuleValidationConcern
  include Portal::PortalsCommonMethods
  
  def index
    if msp_enabled? || multi_account_msp_enabled?
      @multiple_portals = scoper.includes(:logo).order(:name)
    else
      load_settings_objs
    end
    return unless current_account.mee_multiple_portals_erm?
    redirect_to url_generator('/a/admin/portals')
  end

  def settings
    load_settings_objs
    render partial: 'settings'
  end

  def create
    if validator.valid?
      super
      assign_workspaces
      flash[:notice] = I18n.t(:'flash.portal.create.result', name: @multiple_portal.name, url: @multiple_portal.host)
      Itil::MultiPortal::Email::Sender.new(params: { portal: @multiple_portal, old_workspace_ids: [] }).call
    else
      flash[:error] = validator.errors.messages.flat_map { |_field, msgs| msgs }.join(', ')
      render action: 'new'
    end
  end

  def update_settings
    current_account.permissible_domains = params[:account][:permissible_domains]
    rfc_selected = params.dig(:account, :features, :request_for_change)
    if current_account.update!(multiple_portals_update_settings_params)
      enable_restricted_helpdesk(params[:enable_restricted_helpdesk])
      current_account.clear_helpdesk_permissible_domains_configs_from_cache
      current_account.incr_portal_cache_version
      portal_group_ids = check_req_groups(params[:account][:account_additional_settings]) if current_account.portal_config?(:request_for_change)
      update_req_groups_for_rfc(portal_group_ids) if rfc_selected
    end
    apply_virtual_agent_config if va_controlled_rollout_permitted?
    load_settings_objs
    render partial: 'portal_settings'
  end

  def new
    return unless current_account.freshid_org_v2_enabled?
    @auth_configs = current_portal.get_module_data(fetch_authconfig_from_org(current_portal))
    @current_selection = nil
  end

  def edit
    flash[:notice] = I18n.t(params[:toast]) if params[:toast].present?
    return unless current_account.freshid_org_v2_enabled?
    @auth_configs = @multiple_portal.get_module_data(fetch_authconfig_from_org(@multiple_portal))
    @current_selection = @multiple_portal.default_sso&.deep_symbolize_keys
  end

  def update
    if validator.valid?
      @previously_ssl_enabled = current_portal.ssl_enabled?
      params[:product][:portal_attributes][:updated_at] = Time.now.utc
      # Add existing freshid portal data
      if @multiple_portal.preferences[:freshid_portal].present?
        params[:product][:portal_attributes][:preferences][:freshid_portal] = @multiple_portal.preferences[:freshid_portal] if params.dig(:product, :portal_attributes, :preferences).present?
      end
      configs[:virtual_agent] = sync_virtual_agent_portal_config
      old_workspace_ids = @multiple_portal.workspaces.pluck(:display_id)
      if @multiple_portal.update(multiple_portals_update_params[:portal_attributes])
        assign_workspaces
        clear_logo_and_fav_icon
        Itil::MultiPortal::Email::Sender.new(params: { portal: @multiple_portal, old_workspace_ids: old_workspace_ids }).call
        current_account.clear_helpdesk_permissible_domains_configs_from_cache
        flash[:notice] = I18n.t(:'flash.portal.update.result', name: @multiple_portal.name, url: @multiple_portal.host)
        redirect_to redirect_url
      else
        update_error
        render action: :edit
      end
    else
      flash[:error] = validator.errors.messages.flat_map { |_field, msgs| msgs }.join(', ')
      render action: :edit
    end
  end

  def destroy
    old_workspace_ids = @multiple_portal.workspaces.pluck(:display_id)
    url = @multiple_portal.host
    name = @multiple_portal.name
    if @multiple_portal.destroy
      Itil::MultiPortal::Email::Sender.new(params: params.merge({portal: @multiple_portal, old_workspace_ids: old_workspace_ids})).call
        flash[:notice] = I18n.t(:'flash.portal.destroy.result', name: name, url: url)
    end
    redirect_back_or_default redirect_url
  end
  
  def delete_logo
    delete_icon(:logo)    
  end
  
  def delete_favicon
    delete_icon(:fav_icon)
  end

  def launch_to_everyone
    portal = current_account.portals.find(params[:id])
    @virtual_agent_params = portal.va_testing_config.deep_merge(testing_mode: false)
    portal.va_testing_config = build_va_testing_config
    portal.save!
    render json: { success: true, va_testing_config: portal.va_testing_config }
  end

  def portal_info_for_msp_sso_account
    if current_account.multi_account_msp_enabled?
      msp_org_accounts = current_account.organisation.org_accounts
      account_portal_info = get_portal_info_for_org_accounts(msp_org_accounts)
    elsif current_account.msp_enabled?
      account_portal_info = []
      account_portal_info << get_portal_info_for_account(current_account)
    end
    render json: account_portal_info
  end
  
  protected
    def scoper
      return current_account.portals if current_account.mee_multiple_portals_erm?
      current_account.portals.exclude_main_portal
    end

    def sso_default_validate_error(portal)
      flash[:error] = I18n.t('admin.security.invalid_sso')
      @multiple_portal = portal || build_object
      load_other_objects
      @auth_configs = @multiple_portal.get_module_data(fetch_authconfig_from_org(@multiple_portal))
      @current_selection = @multiple_portal.default_sso&.deep_symbolize_keys
      render action: params[:action].eql?('create') ? 'new' : 'edit'
    end

    def build_object
      #params[:product][:portal_attributes] contains the fields for creating portal
      if params[:product]
        @obj = @multiple_portal = scoper.build(multiple_portals_update_params[:portal_attributes])
      else
        @obj = @multiple_portal = scoper.build(default_configs)
      end
    end

    def create_error
      load_other_objects
    end

    def update_error
      load_other_objects
    end
    
    def load_other_objects
      # current_account.solution_categories includes folders which is not required here
      load_settings_objs
      @solution_categories = Solution::Category.customer_categories.from_non_archived_workspaces.pluck(:name, :id)
    end

    def load_settings_objs
      @account = current_account
      @restricted_helpdesk = @account.restricted_helpdesk?
      @req_groups = current_account.portal_config?(:request_for_change) ? get_rfc_requester_groups : nil
    end

    def delete_icon(icon_type)
      portal = scoper.find(params[:id])
      portal.send(icon_type).destroy
      portal.touch
      redirect_back(fallback_location: root_path)
    end

    def redirect_url
      if params[:customize_portal].presence && @multiple_portal.present?
        admin_portal_template_path(@multiple_portal.id) 
      else 
        get_redirect_url
      end
    end

    def get_redirect_url
      case params[:redirect_option]
      when "itil_multiple_portal".freeze
        edit_itil_multiple_portal_path(@multiple_portal.id)
      else
        # reloading Portal.current to check latest changes
        if current_portal.reload.ssl_enabled?
          current_account.mee_multiple_portals_erm? ? url_generator('/a/admin/portals') : itil_multiple_portals_path
        else
          cookies.clear if @previously_ssl_enabled
          response.headers['Strict-Transport-Security'] = "max-age=0;"
          current_account.mee_multiple_portals_erm? ? url_generator('/a/admin/portals') : itil_multiple_portals_url(protocol: "http", host: request.host)
        end
      end
    end

    def enable_restricted_helpdesk action
      restricted_helpdesk = current_account.portal_config?(:restricted_helpdesk)
      if (action == "create" && !restricted_helpdesk) ||
            (action == "destroy" && restricted_helpdesk )
        current_account.features.restricted_helpdesk.send(action)
        current_account.clear_account_features_cache
      end
    end

    def human_name
      :portal
    end

    def feature_check
      # Allow portal add/edit in new MSP offering mode
      # Allow only default portal edit for ITSM
      return if [msp_enabled?, multi_account_msp_enabled?, current_account.features_included?(:multiple_portals), esm_edit_flow?].any?
      render(**(is_native_mobile? ? { json: { requires_feature: false } } : { template: '/errors/non_covered_feature', formats: [:html], locals: {feature: :msp_plugin} }))
    end

  private
    def freshid_v2_sso_migration?
      current_account.freshid_v2_sso_migration?
    end

  def request_for_change
    ActiveModel::Type::Boolean.new.cast(configs[:request_for_change])
  end

  def sync_virtual_agent_portal_config
    va_config = configs.with_indifferent_access[:virtual_agent]
    return current_portal.va_testing_config unless va_controlled_rollout_permitted? && va_config.present?

    @virtual_agent_params = va_config
    update_freddy_virtual_agent_portal_config
    build_va_testing_config
  end

  def configs
    params.dig(:product, :portal_attributes, :configs) || {}
  end

  def validated_va_portal_params
    @_validated_va_portal_params ||= Portal::VaPortalConfigHelper.new(@virtual_agent_params, current_portal.va_testing_config).as_json
  end

  # Build virtual agent testing config and triggers notifications to users
  def build_va_testing_config
    ServiceBot::VaTestingConfig.new(:support_portal, current_portal.va_testing_config, validated_va_portal_params).call
  end

  def apply_virtual_agent_config
    return if @virtual_agent_params.blank?

    current_portal.va_testing_config = build_va_testing_config
    current_portal.save!
    update_freddy_virtual_agent_portal_config
  end

  def check_va_permission
    render json: { error: 'Unauthorized' }, status: :forbidden unless Account.current.virtual_agent_portal_enabled?
  end

  def validate_main_portal_launch
    return unless portal && portal.main_portal?
    return if portal.global_workspace_mapped?
    render json: { error: I18n.t('errors.messages.portal_not_mapped_to_global_workspace') }, status: :unprocessable_entity
  end

    def set_freshid_v2_migration_params
      @multiple_portal = scoper.find_by(id: params[:id])
      migration_info = current_account.freshid_v2_sso_migration_details
      auth_config = fetch_authconfig_from_org(@multiple_portal)
      if auth_config[:sso_configured]
        @sso_configured = true
        @module_name = auth_config[:default_auth] ? I18n.t('admin.security.password_security.default') : auth_config.dig(:entrypoint_details, :name)
        auth_modules = auth_config.dig(:auth_details, 'modules')
        if auth_modules.present?
          @enabled_auths = auth_modules.map do |auth|
            SSO_AUTH_MODES.include?(auth['type']) ? 'SSO' : auth['type'] if auth['enabled']
          end.compact.to_sentence
        end
      end
      @status = @multiple_portal.preferences.dig(:migration_status, :status)
      @sso_test_completed = @multiple_portal.preferences.dig(:migration_status, :test_completed)
      @sso_test_completed_for_all_portals = (BaseRedis.get_key(Redis::RedisKeys.key(:freshid_v2_test_completed, current_account.organisation.domain))&.to_bool || false) if current_account.msp_enabled? || current_account.multi_account_msp_enabled?
      @last_date_of_migration = migration_info[:last_date]
    end

    def update_req_groups_for_rfc(change_request_group_ids)
      account_additional_settings = current_account.account_additional_settings_from_cache
      begin
        if account_additional_settings
          account_additional_settings.additional_settings[:change_request_group_ids] = change_request_group_ids
          account_additional_settings.save!
          update_rfc_for_portal_config change_request_group_ids
        end
      rescue => e
        Rails.logger.error "Requester groups inclusion for Request for Change failed - #{e.message}"
      end
    end

  def update_rfc_for_portal_config(change_request_group_ids)
    current_account.update_rfc_for_portal_config(change_request_group_ids)
  end

    def get_rfc_requester_groups
      return portal_rfc_groups if @account.mee_multiple_portals_erm?
      account_additional_settings = @account.account_additional_settings_from_cache
      account_additional_settings.additional_settings[:change_request_group_ids] if account_additional_settings.additional_settings
    end

    def portal_rfc_groups
      return @account.account_additional_settings_from_cache.additional_settings[:change_request_group_ids] if
        portal.blank? && @account.account_additional_settings_from_cache.additional_settings
      portal.rfc_groups
    end

    def check_req_groups(account_settings)
      account_settings[:change_request_group_ids] if account_settings && account_settings[:change_request_group_ids]
    end

    def get_portal_info_for_org_accounts(msp_org_accounts)
      accounts_portal_info = []
      account = Account.current
      msp_org_accounts.each do |msp_org_account|
        Sharding.select_shard_of(msp_org_account.account_id) do
          Sharding.run_on_replica do
            begin
              acc = Account.fetch_by_id(msp_org_account.account_id).make_current
              next if !acc.multi_account_msp_enabled? || acc.is_sandbox?
              accounts_portal_info << get_portal_info_for_account(acc)
            ensure
              Account.reset_current_account
            end
          end
        end
      end
      account.make_current
      accounts_portal_info
    end

    def get_portal_info_for_account(account)
      main_portal_info = account.main_portal_from_cache&.fetch_portal_info
      main_portal_info[:account_id] = account.id
      main_portal_info[:full_domain] = account.full_domain
      secondary_portals_info = []
      account.portals.exclude_main_portal.each { |secondary_portal| secondary_portals_info << secondary_portal.fetch_portal_info }
      { main_portal: main_portal_info, secondary_portals: secondary_portals_info}
    end

  def multiple_portals_update_params
    if Account.current.mee_multiple_portals_erm?
      configs[:change_request_group_ids] = [] if configs && !request_for_change
      params.require(:product).permit(portal_attributes: [:name, :description, :permissible_domains, :department_id, :portal_url, :language, :ssl_enabled, :sso_enabled, sso_options: {}, solution_category_ids: [], logo_attributes: {}, fav_icon_attributes: {}, preferences: {}, configs: [:signup_link, :anonymous_tickets, :open_solutions, :auto_suggest_solutions, :portal_requester_search, :request_for_change, { change_request_group_ids: [] }, { virtual_agent: {} } ]])
    else
      params.require(:product).permit(portal_attributes: [:name, :department_id, :portal_url, :language, :ssl_enabled, :sso_enabled, sso_options: {}, solution_category_ids: [], logo_attributes: {}, fav_icon_attributes: {}, preferences: {}])
    end
  end

  def extract_virtual_agent_params
    @virtual_agent_params = params[:account].delete(:virtual_agent)
  end

  def update_freddy_virtual_agent_portal_config
    FreddyConfigs.update_configs({ virtual_agent_portal: validated_va_portal_params[:enabled] })
  end

  def multiple_portals_update_settings_params
    params.require(:account).permit(features: {})
  end

  def assign_workspaces
    return unless Account.current.mee_multiple_portals_erm? && @multiple_portal.persisted?
    if WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')
      @multiple_portal.workspaces = params.dig(:product, :portal_attributes, :workspaces)
    else
      @multiple_portal.workspaces = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    end
  end

  def validator
    @_validator ||= Portal::MultiplePortalValidator.new(params: params[:product][:portal_attributes], id: params[:id])
  end

  def esm_edit_flow?
    Account.current.mee_multiple_portals_erm? && Account.current.itsm? && (defined?(params) && %w[edit update].include?(params[:action].to_s))
  end

  def msp_client_portal_delete
    return unless Account.current.features_included?(:multiple_portals)
    return if portal.msp_client.blank?
    flash[:error] = I18n.t('flash.portal.destroy.msp_client', msp_client_name: portal.msp_client.name)
    redirect_back fallback_location: :new
  end

  def portal
    @portal ||= current_account.portals.find_by(id: params[:id])
  end

  def attributes
    multiple_portals_update_params.dig(:portal_attributes)
  end

  def default_configs
    return {} unless current_account.mee_multiple_portals_erm?
    return Portal::DEFAULT_ATTRIBUTES if Account.current.features_included?(:multiple_portals)
    Portal::DEFAULT_ATTRIBUTES.deep_merge(
	    configs: {
	        request_for_change: true,
	        change_request_group_ids: current_account.change_request_group_ids
	    }
	)
  end
end
