class Admin::SecurityController <  Admin::AdminController

  include FDPasswordPolicy::Constants
  include Freshid::ControllerMethods
  include GlobalOnlyModuleValidationConcern
  helper AccountsHelper

  before_action :load_whitelisted_ips, :load_password_policies, only: :index
  before_action :load_account, only: [:index, :update]
  before_action :load_attachment_extensions, only: [:index, :update]
  before_action :set_session_timeout, only: :update
  before_action :check_for_multi_account_msp, only: :update, if: -> { current_account.multi_account_msp_enabled? && current_account.freshid_enabled? }
  before_action :set_freshid_v2_migration_params, only: :index, if: :freshid_v2_sso_migration?
  # Before action is only for HTML requests, skip this for react requests
  before_action :redirect_to_b_admin_servicedesk_settings, only: :index, if: -> { request.format.html? && current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin) }
  before_action :validate_mee_multiple_portals_erm_flag, only: [:index]
  def index
    @portal = current_account.main_portal_from_cache
    return unless current_account.freshid_org_v2_enabled?
    @auth_configs = @portal.get_module_data(fetch_authconfig_from_org(@portal))
    @current_selection = @portal.default_sso&.deep_symbolize_keys
    respond_to do |format|
      format.html { render action: :index }
      format.json { render json: Admin::SdSettingsBlueprint.render(@account, view: :sd_settings, root: :account) }
    end
  end
 
 def update
   portal_save = true
   params.dig(:account, :authenticate_public_url).to_s.to_bool ? restrict_public_url : open_public_url
   if current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin)
     set_ticket_sharing_configs if !params.dig(:account, :ticket_sharing_public_url).nil? || !params.dig(:account, :ticket_sharing_restricted_group_or_workspace).nil?
   else
     set_ticket_sharing_configs if params.dig(:account, :ticket_sharing_public_url).present? || params.dig(:account, :ticket_sharing_restricted_group_or_workspace).present?
   end
   previously_ssl_enabled = current_portal.ssl_enabled?
   @account.account_configuration.contact_info[:notification_emails] = params[:account][:account_configuration_attributes]
   params[:account][:csp].to_bool ? current_account.enable_csp : current_account.disable_csp  if params[:account][:csp] && current_account.csp_toggle?
   if current_account.features_included?(:whitelisted_ips) && (!current_account.esm_multiple_portals_itsm? || current_account.msp_enabled?)
      whitelisted_ip_params = ParamsHelper.mark_unsafe(params: params[:account][:whitelisted_ip_attributes])
      @account.whitelisted_ips.load_target
      existing_whitelisted_ip = @account.whitelisted_ips.first
      if whitelisted_ip_params[:enabled].to_bool
        @whitelisted_ips = existing_whitelisted_ip || @account.whitelisted_ips.build
        @whitelisted_ips.assign_attributes(whitelisted_ip_params)
        @whitelisted_ips.portal = current_portal
        @whitelisted_ips.load_ip_info(request.env['CLIENT_IP'])
      elsif existing_whitelisted_ip
        existing_whitelisted_ip.enabled = whitelisted_ip_params[:enabled]
        existing_whitelisted_ip.portal = current_portal
      end
    end
    # :main_portal_attributes - was used to store only SSO options.
    # For FreshID V2 enabled accounts, disabling SSO settings and moving to FreshID
    if !@account.esm_multiple_portals_itsm? || current_account.features_included?(:msp_plugin)
      @account.main_portal_attributes = params[:account][:main_portal_attributes] unless @account.freshid_org_v2_enabled?
      auth_module = current_portal.get_sso_config(params.dig('account', 'sso_redirect'), current_portal.get_module_data(fetch_authconfig_from_org(@account.main_portal)))
      default_sso = auth_module.present? ? auth_module.transform_keys(&:to_s) : nil
      portal_save = false if current_account.freshid_org_v2_enabled? && params.dig('account', 'sso_redirect').present? && default_sso.nil?
      @account.main_portal.preferences.delete('sso_redirect') if @account.main_portal && @account.main_portal.default_sso&.present? && params.dig('account', 'sso_redirect').nil?
      @account.main_portal.preferences['sso_redirect'] = default_sso if current_account.freshid_org_v2_enabled? && default_sso.present?
      # check @account.main_portal's sso before saving Password Policy
      set_password_policies unless @account.main_portal.sso_enabled?
    end
    # accepts and save the service desk settings params if new portals UI is enabled.
    # general settings (Primary Language, Date Format, Currency, Time Format, Time Zone, Next Ticket ID) is moved to the Security Settings page.
    set_service_desk_params if current_account.mee_multiple_portals_erm?
    @account.permissible_domains = params.dig(:account, :permissible_domains) if params.dig(:account, :permissible_domains).present?
    if portal_save && @account.save
      update_attachment_extensions
      if params[:account][:restricted_helpdesk].present?
        enable_restricted_helpdesk_from_param
        @account.clear_helpdesk_permissible_domains_configs_from_cache
      end
      # reloading Account, Portal current objects to check latest changes
      @account.make_current
      respond_to do |format|
        format.html do
          flash[:notice] = Account.current.mee_multiple_portals_erm? ? t(:'flash.sd_settings.update.success') : t(:'flash.sso.update.success')
          if current_portal.reload.ssl_enabled?
            redirect_to admin_home_index_path
          else
            cookies.clear if previously_ssl_enabled
            response.headers['Strict-Transport-Security'] = "max-age=0;"
            redirect_to admin_home_index_url(protocol: "http", host: request.host)
          end
        end
        format.json { render json: { success: true, message: I18n.t(:'flash.sd_settings_itsm.update.success') } }
      end
    else
      flash[:error] = t("admin.security.invalid_sso") unless portal_save
      @portal = current_account.main_portal_from_cache
      load_whitelisted_ips
      load_password_policies
      respond_to do |format|
        format.html { render action: :index }
        format.json { render json: { errors: format_errors(@account.errors) }, status: :bad_request }
      end
    end
  end
 
  protected

  def load_attachment_extensions
    @attachment_extensions = @account.whitelisted_attachment_extensions
    @allow_empty_extension = @account.allow_empty_extension?
    @has_attachment_extensions = @attachment_extensions.present?
  end

  private

  def redirect_to_b_admin_servicedesk_settings
    redirect_to '/b/admin/servicedesk-settings'
  end

  def validate_mee_multiple_portals_erm_flag
    if Account.current.mee_multiple_portals_erm?
      # Flag is ON – Redirect to new route if accessed via old route
      redirect_to admin_servicedesk_settings_path if request.path == '/admin/security'
    else
      # Flag is OFF – Render 404 if accessed via new route
      render file: Rails.root.join('public/404.html'), formats: [:html], status: :not_found, layout: false if request.path == '/admin/servicedesk-settings'
    end
  end

  # params[:account][:restricted_helpdesk] can be "1"/"0" or "create"/"destroy".
  # Maps to create (enable) or destroy (disable).
  def enable_restricted_helpdesk_from_param
    restricted_helpdesk_value = params.dig(:account, :restricted_helpdesk).to_s
    action = case restricted_helpdesk_value
             when "1", "create" then "create"
             else "destroy"
    end
    @account.features.restricted_helpdesk.send(action)
    @account.clear_account_features_cache
  end

  def attachment_extensions_params
    extensions = RailsFullSanitizer.sanitize(params[:account][:whitelisted_attachment_extensions]).split(',')
    extensions.map { |ext| ext.first.eql?('.') ? ext.downcase.strip : ('.' + ext).downcase.strip }
  end

  def update_attachment_extensions
    if (params[:whitelist_attachment_extensions].to_s.to_bool || params[:account][:whitelist_attachment_extensions].to_s.to_bool) && !attachment_extensions_params.empty?
      config = Config.whitelisted_attachment_extensions_config || {}
      config[:whitelisted_attachment_extensions] = attachment_extensions_params
      config[:allow_empty_extension] = params[:account][:allow_empty_extension].to_s.to_bool ? true : false
      Config.whitelisted_attachment_extensions = config
    else
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      Config.destroy_whitelisted_attachment_extensions!
    end
  end

  def set_freshid_v2_migration_params
    @portal = current_account.main_portal_from_cache
    current_account.add_freshid_v2_sso_migration_details(:test_completed, true) unless @portal.sso_enabled?
    auth_config = fetch_authconfig_from_org(@portal)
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
    if !@portal.sso_enabled?
      if @sso_configured.eql?(true)
        current_account.add_freshid_v2_sso_migration_details(:test_completed, false)
        @status = Portal::MIGRATION_STATUS_MAP[:not_matched]
      else
        current_account.add_freshid_v2_sso_migration_details(:test_completed, true)
        @status = Portal::MIGRATION_STATUS_MAP[:matched]
      end
    end
    migration_info = current_account.freshid_v2_sso_migration_details
    @sso_test_completed = migration_info[:test_completed]&.to_bool
    @status = Portal::MIGRATION_STATUS_MAP[:verified] if @sso_test_completed && @portal.sso_enabled?
    @sso_test_completed_for_all_portals = (BaseRedis.get_key(Redis::RedisKeys.key(:freshid_v2_test_completed, current_account.organisation.domain))&.to_bool || false) if current_account.msp_enabled? || current_account.multi_account_msp_enabled?
    @last_date_of_migration = migration_info[:last_date]
  end

  def load_whitelisted_ips
    if current_account.features_included?(:whitelisted_ips)
      @whitelisted_ips = current_account.whitelisted_ip_from_cache || current_account.whitelisted_ips.build
    end
  end

  def load_account
   @account = current_account  
  end

  def set_password_policies
    if params[:password_policy]
      set_contact_policy
      set_agent_policy
    end
  end

  def set_contact_policy
    if(params[:contact_policy] != "none" and params[:password_policy][:contact])
      load_contact_policy
      @contact_policy.policies = params[:password_policy][:contact][:policies]
      @contact_policy.configs = params[:password_policy][:contact][:configs] || {}
    end
  end 

  def set_agent_policy
    if(params[:agent_policy] != "none" and params[:password_policy][:agent])
      load_agent_policy
      @agent_policy.policies = params[:password_policy][:agent][:policies]
      @agent_policy.configs = params[:password_policy][:agent][:configs] || {}
    end
  end

  def load_password_policies
    load_contact_policy
    load_agent_policy
  end

  def load_contact_policy
    @contact_policy = current_account.contact_password_policy || current_account.build_contact_password_policy
  end

  def load_agent_policy
     @agent_policy = current_account.agent_password_policy || current_account.build_agent_password_policy
  end

  def set_session_timeout
    if params[:account][:session_timeout_enabled] && params[:account][:session_timeout_enabled].to_s.to_bool
      @account.session_timeout = if current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin)
        params[:account][:session_timeout_time].to_i
      else
        params[:session_timeout]["0"][:session_timeout_time].to_i
      end
    else
      @account.session_timeout = nil
    end
    session.delete(:expires_at)
  end

  def format_errors(errors)
    # Use full_messages for properly formatted messages, but preserve field and code from original errors
    formatted_errors = ErrorHelper.format_error(errors)
    full_messages = errors.full_messages
    formatted_errors.map.with_index do |formatted_error, index|
      {
        field: formatted_error.field,
        message: full_messages[index],
        code: formatted_error.code
      }
    end
  end

  def check_for_multi_account_msp
    return if params.dig(:account, :main_portal_attributes, :sso_enabled).nil?
    params[:account][:main_portal_attributes][:sso_enabled] = false
    params[:account][:main_portal_attributes][:sso_options] = nil
  end

  def open_public_url
    return if @account.public_url_opened?
    # Add flag in account_additional_settings if current_account is restricted by default.
    # Else Clear the Flag.
    @account.public_url_restricted_by_default? ? @account.enable_public_url! : @account.clear_public_url!
  end

  def restrict_public_url
    return if @account.public_url_restricted?
    # Add flag in account_additional_settings if current_account is open by default ( Older Accounts ).
    # Else Clear the Flag.
    @account.public_url_restricted_by_default? ? @account.clear_public_url! : @account.enable_public_url!
  end

  def set_ticket_sharing_configs
    ticket_sharing_public_url = params.dig(:account, :ticket_sharing_public_url)
    ticket_sharing_restricted_group_or_workspace = params.dig(:account, :ticket_sharing_restricted_group_or_workspace)
    current_account.account_additional_settings.additional_settings[:ticket_sharing_public_url] = ticket_sharing_public_url.to_s.to_bool
    current_account.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] = ticket_sharing_restricted_group_or_workspace.to_s.to_bool

    requester_share_tickets = params.dig(:account, :requester_share_tickets)
    if requester_share_tickets.to_s.to_bool
      current_account.features.requester_share_tickets.create unless current_account.features_included?(:requester_share_tickets)
      current_account.account_additional_settings.additional_settings[:ticket_sharing_for_requester_option] = params.dig(:account, :ticket_sharing_for_requester_option)
    else
      current_account.features.requester_share_tickets.destroy
    end
  end

  def set_service_desk_params
    sd_params = if current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin)
      permit_params_esm_multiple_portals_itsm
    else
      sd_permit_params
    end
    @account.account_additional_settings[:date_format] = sd_params.dig(:account_additional_settings_attributes, :date_format)
    @account.account_additional_settings[:currency_symbol] = sd_params.dig(:account_additional_settings_attributes, :currency_symbol)
    set_show_all_tickets_from_sd_params(sd_params) if sd_params.dig(:account_additional_settings_attributes).key?(:show_all_tickets)
    @account.time_zone = sd_params[:time_zone]
    @account.time_format = sd_params[:time_format]
    @account.ticket_display_id = sd_params[:ticket_display_id]
    sd_params[:main_portal_attributes][:updated_at] = Time.zone.now
    sd_params[:main_portal_attributes].extract!(:language) if @account.features_included?(:multi_language) && @account.supported_languages.size > 0
    @account.main_portal_attributes = sd_params[:main_portal_attributes]
  end

  def set_show_all_tickets_from_sd_params(sd_params)
    @account.account_additional_settings.additional_settings[:show_all_tickets] =
      ActiveModel::Type::Boolean.new.cast(sd_params.dig(:account_additional_settings_attributes, :show_all_tickets))
  end

  def sd_permit_params
    params.require(:account).permit(:time_zone, :time_format, :ticket_display_id, account_additional_settings_attributes: [:date_format, :currency_symbol, :show_all_tickets], main_portal_attributes: [:id, :language, :updated_at])
  end

  def permit_params_esm_multiple_portals_itsm
    params.require(:account).permit(
      :time_zone,
      :time_format,
      :ticket_display_id,
      :session_timeout_enabled,
      :session_timeout_time,
      :authenticate_public_url,
      :requester_share_tickets,
      :ticket_sharing_public_url,
      :ticket_sharing_restricted_group_or_workspace,
      :ticket_sharing_for_requester_option,
      :allow_empty_extension,
      :restricted_helpdesk,
      :permissible_domains,
      :whitelist_attachment_extensions,
      :whitelisted_attachment_extensions,
      account_additional_settings_attributes: [:date_format, :currency_symbol, :show_all_tickets],
      main_portal_attributes: [:id, :language, :updated_at],
      account_configuration_attributes: [],
    )
  end
end
