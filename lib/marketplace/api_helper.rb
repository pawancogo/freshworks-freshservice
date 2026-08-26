module Marketplace::ApiHelper
  include Marketplace::ApiMethods
  include Marketplace::ApiUtil
  include Workflow::OrchestrationData

  def installed_mkp_apps(display_page = nil)
    begin
      page = Marketplace::Constants::DISPLAY_PAGE[display_page]
      installed_mkp_apps_list(page)
      return error_message if error_status?(@installed_list)
      page == Marketplace::Constants::DISPLAY_PAGE[:integrations_list] ? installed_mkp_app_details : @installed_list.body
    rescue Exception => e
      Rails.logger.debug "Error while fetching installed plugs: \n#{e.message}\n#{e.backtrace.join("\n")}"
      NewRelic::Agent.notice_error(e)
      error_message
    end
  end

  def installed_mkp_apps_v2
    begin
      OpenTelemetry.tracer_provider.tracer.in_span("marketplace/api_helper/get_installed_apps/plugs") do
        get_installed_apps
      end
    rescue Exception => e
      error_message
    end
  end

  def clear_orc_apps_cache
    return unless Account.current.workflow_apps? || Account.current.workflow_orchestration?
    key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
    key = MemcacheKeys.key(:cloud_management_apps_v1, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def seed_orch_wf_data
    # populate default workflows if app is installed or app config is updated or app is reinstalled .
    return unless current_account.workflow_orchestration? && current_account.service_catalog_enabled? && !current_account.is_sandbox?
    config_info = account_configs.body
    return unless config_info['is_wf_toggle_enabled']
    SidekiqWorker.enqueue(Workflow::SeedOrchWfWorker, { app_name: @extension["name"], config:config_info, account_id: Account.current.id } )
  end

  def can_render_mkp_apps_on_dev?
    Rails.env.development? ? (ENV['RENDER_MKP_APPS_ON_DEV'] == "true".freeze || params[:dev] == "true".freeze) : true
  end

  def theme
    (current_user.presence && current_user.theme_preference) || 'light'
  end

  def fetch_marketplace_attributes
    {
      mkp_auth_token: auth_token,
      mkp_api_key: MarketplaceConfig::DATA_PIPE_KEY,
      mkp_region: MarketplaceConfig::MKP_REGION,
      pod: PodConfig['CURRENT_POD'],
      tenant_id: MarketplaceConfig::TENANT_ID,
      marketplace_encrypted_param: current_account.encrypt_marketplace_gallery_data(),
      theme: theme,
      workspace_level_app_installation_enabled: current_account.workspace_level_app_installation_enabled?,
      workspace_ids: current_user.allowed_workspace_ids
    }.to_json
  end

  private

    def get_installed_apps
      @installed_mkp_apps = []
      params = { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}, #{Marketplace::Constants::EXTENSION_TYPE[:custom_app]}", enabled: true }
      key = MemcacheKeys.key(:installed_mkp_apps_v2, current_account.id)
      installed_list = mkp_memcache_fetch(key, MarketplaceConfig::CACHE_INVALIDATION_TIME) do
        installed_extensions(params)
      end
      return error_message if error_status?(installed_list)
      
      installed_list.body.try(:each) do |installed_mkp_app|
        extn_detail = extension_details(installed_mkp_app['extension_id'], installed_mkp_app['extension_type']).body
        @installed_mkp_apps << {:extension_details => extn_detail, :installation_details => installed_mkp_app}.merge!(has_agent_oauth_feature?(extn_detail) ? {
                                  authorize_url: authorize_url(extn_detail), reauthorize_url: reauthorize_url(extn_detail, installed_mkp_app)
                                  } : {})
      end
    end

    def installed_mkp_apps_list(page)
      # key = MemcacheKeys::INSTALLED_FRESHPLUGS % { 
      #       :page => page, :account_id => current_account.id }
      cache_invalidation = (page == Marketplace::Constants::DISPLAY_PAGE[:integrations_list]) ? 
                           MarketplaceConfig::INTEGRATIONS_CACHE_INVD_TIME : 
                           MarketplaceConfig::CACHE_INVALIDATION_TIME
      req_hash = key_params_hash(page)
      @installed_list ||= mkp_memcache_fetch(req_hash[:key], cache_invalidation) do
        installed_extensions(req_hash[:params])
      end
    end

    def installed_mkp_app_details
      installed_mkp_apps, installed_custom_apps = [], []
      @installed_list.body.try(:each) do |installed_mkp_app|
        extension_details = extension_details(installed_mkp_app['extension_id'], installed_mkp_app['extension_type']).body
        next if extension_details['app_type'] == Marketplace::Constants::APP_TYPE[:hidden]
        installed_extension_details = { :extension_details => extension_details }
                                        .merge({:installation_details => installed_mkp_app})
        if custom_app?(extension_details['app_type'], installed_mkp_app['extension_type'])
          installed_custom_apps << installed_extension_details
        else
          installed_mkp_apps << installed_extension_details
        end
      end
      { :installed_mkp_apps => installed_mkp_apps, :installed_custom_apps => installed_custom_apps }
    end

    def custom_app?(app_type, extension_type)
      # TODO: app_type should be removed after new ext type is added for custom app
      app_type == Marketplace::Constants::APP_TYPE[:custom] || 
      extension_type == Marketplace::Constants::EXTENSION_TYPE[:custom_app]
    end

    def key_params_hash(page)
      {
        key: page ? MemcacheKeys.multi_key(:installed_freshplugs, page, Account.current.id) : MemcacheKeys.key(:installed_mkp_apps_v2, current_account.id),
        params: page ? installed_params(page) : { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}, #{Marketplace::Constants::EXTENSION_TYPE[:custom_app]}", enabled: true }
      }
    end

    def installed_params(page)
      installed_params = { type: Marketplace::Constants::INSTALLED_LIST_EXTENSION_TYPES}
      return installed_params.merge!( {
          include: Marketplace::Constants::SECURE_IPARAMS
      }) if page == Marketplace::Constants::DISPLAY_PAGE[:integrations_list]
      installed_params.merge!(
        { 
          display_page: page,
          enabled: true 
        })
    end

    def plug_code_from_cache(version_id)
      key = MemcacheKeys::FRESHPLUG_CODE % { :version_id => version_id }
      mkp_memcache_fetch(key, MarketplaceConfig::CACHE_INVALIDATION_TIME) do
        plug_code_from_s3(version_id)
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
    end

    def plug_code_from_s3(version_id)
      s3_id = version_id.to_s.reverse
      URI.open("https://#{MarketplaceConfig::CDN_STATIC_ASSETS}/#{s3_id}/#{Marketplace::Constants::PLG_FILENAME}").read
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
    end

    def freshplug_script(installed_plug)
      script = plug_code_from_cache(installed_plug[:version_id])

      unless script.blank?
        liquid_objs = freshplug_liquids(installed_plug)
        Liquid::Template.parse(script.gsub("}}", " | encode_html}}")).render(liquid_objs, 
            filters: [Integrations::FdTextFilter],
            :registers => { :plug_asset => installed_plug[:version_id]}).html_safe
      else
        error = []
        error << %(<div class='alert alert-error'>)
        error << t('marketplace.apps_unavailable')
        error << %( </div> )
        error.join(" ").html_safe
      end
    end

    def freshplug_liquids(installed_plug)
      config_liquids = installed_plug[:configs].blank? ? {} : {'iparam' => IparamDrop.new(installed_plug[:configs]) }
      default_liquids.merge(config_liquids).merge({'app_id' => "app_#{installed_plug[:extension_id]}_#{installed_plug[:version_id]}"})
    end

    def default_liquids
      defaults = { 'current_user' => current_user, 
                   'account_id' => current_account.id,
                   'portal_id' => current_portal.id }
      liquid_objs = @ticket ? { 'ticket' => @ticket, 'requester' => @ticket.requester} : 
                              { 'requester' => @user}
      defaults.merge(liquid_objs)
    end

    def error_message
      { :error => "Error while fetching installed plugs" }
    end

    def has_agent_oauth_feature?(extension_detail)
      extension_detail['features'].include?(Marketplace::Constants::AGENT_OAUTH)
    end

    def authorize_url(extension_details)
      oauth_handshake(false, extension_details['extension_id'], extension_details['version_id'], {}, '')
    end

    def reauthorize_url(extension_details, installation_details)
      oauth_handshake(true, extension_details['extension_id'], extension_details['version_id'], {}, installation_details['installed_extension_id'])
    end

end
