class Admin::Marketplace::InstalledExtensionsController <  Admin::AdminController
  include Marketplace::ApiMethods
  include Marketplace::ApiUtil
  include Marketplace::HelperMethods
  include Marketplace::InstExtControllerMethods
  include Marketplace::ApiHelper

  before_action :verify_oauth_callback , only: [:oauth_callback]
  before_action :extension, only: [:install, :reinstall, :uninstall, :oauth_callback, :new_configs, :edit_configs, :new_oauth_iparams, :edit_oauth_iparams, :edit_oauth_configs, :update_config, :enable, :disable]
  before_action :extension_has_config?, only: [:new_configs, :edit_configs]
  before_action :verify_billing_info, only: [:install, :reinstall], if: :paid_app?
  after_action :clear_orc_apps_cache, only: [:install, :reinstall, :uninstall, :update_config, :enable, :disable], if: proc { @extension && @extension['categories'].include?(Va::OrchestrationConstants::ORC_CATEGORY) }
  after_action :seed_orch_wf_data, only: [:install, :reinstall, :update_config], if: proc { @extension && @extension['categories'].include?(Va::OrchestrationConstants::ORC_CATEGORY) }

  rescue_from Exception, :with => :mkp_exception

  def new_configs
    params[:page] = "iparams"
    configs_page
    @configs = get_configs_from_installed if %w(update upgrade).include?(params[:installation_type])
    render 'admin/marketplace/installed_extensions/configs'
  end

  def new_oauth_iparams
    oauth_iparams_page
    params[:page] = "oauth_iparams"
    @configs = get_configs_from_installed['oauth_iparams'] if params[:installation_type] == 'settings'
    render 'admin/marketplace/installed_extensions/configs'
  rescue => e
    render_error_response
  end

  def edit_oauth_iparams
    params[:page] = "oauth_iparams"
    acc_config = account_configs
    render_error_response && return if error_status?(acc_config)
    oauth_iparams_page
    @configs = acc_config.body['oauth_iparams']
    render 'admin/marketplace/installed_extensions/configs'
  rescue => e
    render_error_response
  end


  def edit_configs
    params[:page] = 'iparams'
    if params[:installation_type] == 'upgrade'.freeze
      token_update = update_oauth_params    # Returns 500 when we click on the retry button after initial failure. So, the customer will be forced to re-authenticate.
      render_error_response && return if token_update.status.between?(400, 599)
    end
    acc_config = account_configs
    render_error_response && return if error_status?(acc_config)
    configs_page
    @configs = acc_config.body
    render 'admin/marketplace/installed_extensions/configs'
    end

  def iframe_configs
    iframe_details = iframe_settings
    render_error_response and return if error_status?(iframe_details)
    iframe_url = iframe_details.body["url"]
    render_error_response(:bad_request) and return if iframe_url.blank?
    iframe_params = get_iframe_params(iframe_details.body)
    encrypted_iframe_params = iframe_token(iframe_details.body, iframe_params)
    return unless encrypted_iframe_params
    @iframe_url = Liquid::Template.parse(iframe_url).render({"encryptedParams" => encrypted_iframe_params})
    render 'admin/marketplace/installed_extensions/iframe_configs', :status => iframe_details.status
  end

  def install
    account_configs = account_configs_values
    if account_configs[:error]
      flash[:notice] = account_configs[:error]
      head account_configs[:status]
    else
      install_ext = install_extension(install_params(account_configs))
      flash[:notice] = t('marketplace.install_action.success') if install_ext.status == 200
      render :json => install_ext.body, :status => install_ext.status 
    end
  end

  def oauth_install
    render :json => { :redirect_url => oauth_handshake }
  end

  def edit_oauth_configs   
    # Reauthorize an oauth app will always upgrade the version if there is any new version
    version_id = @extension['version_id']
    render json: { redirect_url: oauth_handshake(false, params[:extension_id], version_id) }
  end

  # def oauth_configs (dead code)
  #   $redis_mkp.mapped_hmset(redis_key, params['configs']) unless params['configs'].blank?
  #   callback_path = "/admin/marketplace/installed_extensions/#{params[:extension_id]}/#{params[:version_id]}/oauth_callback"
  #   if params['upgrade']
  #     callback_path = "#{callback_path}?upgrade=true"
  #   end
  #   oauth_handshake(callback_path)
  # end


  def oauth_callback
    redirect_url = "/integrations/applications/##{params[:extension_id]}_configs"
    redirect_to redirect_url
  end

  def reinstall
    prev_version_addon = previous_version_addon
    return unless prev_version_addon
    account_configs = account_configs_values(nil, true)
    if account_configs[:error]
      flash[:notice] = account_configs[:error]
      render :json => false, :status => account_configs[:status]
    else
      update_ext(install_params(account_configs).deep_merge(prev_version_addon))
    end
  end

  def uninstall
    uninstall_ext = uninstall_extension(uninstall_params)
    render :json => uninstall_ext.body, :status => uninstall_ext.status
  end

  def enable
    update_ext = update_extension(enable_params)
    head update_ext.status
  end

  def disable
    update_ext = update_extension(disable_params)
    head update_ext.status
  end


  def update_config
    configs = params[:configs].blank? ? {} : JSON.parse(params[:configs]) rescue {}
    update_ext(update_config_params(configs))
  end

  def app_status
    resp = fetch_app_status
    if resp.status == 202
      head resp.status
    else
      flash[:notice] = t("marketplace.#{params[:event]}_action.success") if params[:event].present?
      render :json => resp.body, :status => resp.status
    end
  end


  private

  def update_oauth_params
    account_configs
    configs = @account_configs.body
    configs = account_configs_values(configs, false)
    return {status: 200} unless @extension['features'].present? and @extension['features'].include?('oauth')
    return {status: configs[:status]} if configs.blank? and configs[:oauth_configs].blank? and configs[:status] = 500 # Returning if fetch_tokens throws error.
    patch_update_extension(install_params(configs))
  end

  def account_configs_values(app_configs = nil, is_reinstall = false)
    app_configs = params_hash(params[:configs]) if app_configs.blank?
    if app_configs.blank?
      configs = {}
    else
      configs = ParamsHelper.hash_like?(app_configs) ? app_configs : (JSON.parse(app_configs) rescue {})
    end
    # configs = app_configs.blank? ? {} : JSON.parse(app_configs) rescue {}
    # Not updating oauth tokens when we save as it's already updated when we show the settings page.
    if @extension['features'].present? and @extension['features'].include?('oauth') and !is_reinstall
      account_tokens = fetch_tokens
      if error_status?(account_tokens)
        response = {:status => 500 , :error => t('marketplace.install_action.token_error')}
        return response
      end
      configs = configs.merge({:oauth_configs => account_tokens.body})
    end
    configs
  end



  def update_ext(update_ext_params)
    update_ext = update_extension(update_ext_params)
    flash[:notice] = t('marketplace.update_action.success') if update_ext.status == 200
    render :json => update_ext.body, :status => update_ext.status
  end


  def update_config_params(configs)
    config_params = {
        :extension_id => params[:extension_id],
        :version_id => params[:version_id], 
        :configs => configs }
    if configs.present? && configs[:oauth_configs].present?
      config_params[:oauth_configs] = configs[:oauth_configs]
      config_params[:configs].extract!(:oauth_configs)
    end
    config_params
  end

  def update_params
    {
      :configs => params[:configs],
      :version_id => params[:version_id]
    }
  end

  # def redis_key(dead code)
  #   "freshapps_" + Account.current.id.to_s + "_" + params[:version_id]
  # end

  def install_params(configs)
    inst_params = {
                    extension_id: params[:extension_id],
                    version_id: params[:version_id],
                    configs: configs,
                    enabled: Marketplace::Constants::EXTENSION_STATUS[:enabled],
                    type: @extension['type'],
                    options: @extension['page_options'],
                    events: @extension['events'] || {},
                    account_full_domain: current_account.full_domain,
                    organisation_id: current_account.organisation.org_uid,
                    freshid_account_id: current_account.freshid_account_id
                  }
                  .merge(params[:installed_version] ? {:installed_version => params[:installed_version]} : {})
    inst_params.merge!(paid_app_params) if paid_app? && !addon_added_to_subscription?
    if configs.present? && configs[:oauth_configs].present?
      inst_params[:oauth_configs] = configs[:oauth_configs]
      inst_params[:configs].extract!(:oauth_configs)
    end
    inst_params
  end

    def uninstall_params
      { :extension_id => params[:extension_id],
        :version_id => params[:version_id],
        :events => @extension['events'] || {},
        :account_full_domain => current_account.full_domain
      }.merge(paid_app_params)
    end

    def enable_params
      { :extension_id => params[:extension_id],
        :enabled => Marketplace::Constants::EXTENSION_STATUS[:enabled] }
    end

    def disable_params
      { :extension_id => params[:extension_id],
        :enabled => Marketplace::Constants::EXTENSION_STATUS[:disabled] }
    end

    # def account_configurations(configs, acc_configs)(dead code)
    #   @account_configurations = []
    #   configs.each do |config|
    #     if config['field_type'] == Marketplace::Constants::FORM_FIELD_TYPE[:text]
    #       config['default_value'] = acc_configs[config['name']]
    #     else
    #       config['default_value'].delete(acc_configs[config['name']])
    #       config['default_value'].unshift(acc_configs[config['name']])
    #     end
    #     @account_configurations << config
    #   end
    #   @account_configurations
    # end

    def verify_billing_info
      return if current_account.active?
      head :ok, status: 400
    end

    def verify_oauth_callback
      if params[:code].blank?
        if params[:is_reauthorize]
          notice_message = t('marketplace.install_action.success')
        else
          notice_message = t('marketplace.install_action.auth_error')
        end
        redirect_to('/integrations/applications', :flash => {:notice => notice_message}) and return
      end
    end

    def previous_version_addon
      installed_extension = installed_extension_details
      render_error_response and return false if error_status?(installed_extension)
      installed_version_id = installed_extension.body['version_id']

      if installed_version_id != params[:version_id] && paid_app?
        installed_version = version_details(installed_version_id)
        render_error_response and return false if error_status?(installed_version)

        addon_id = installed_version.body['addons'].find { |data| data['currency_code'] == current_account.currency_name }['addon_id']
        return { :billing => { :previous_version_addon => addon_id }.merge(
                 paid_app? ? {} : account_params) } if addon_id
      end
      return {}
    end

    def get_configs_from_installed
      acc_config = account_configs(params[:installed_version])
      render_error_response && return if error_status?(acc_config)
      acc_config.body
    end
end
