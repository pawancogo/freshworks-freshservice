module Admin::Marketplace::ExtensionsHelper

  include Admin::Marketplace::CommonHelper
  include SubscriptionsHelper
  include Marketplace::HelperMethods

  def install_url
    if is_external_app?
      @extension['options']['redirect_url']
    elsif is_ni?
      install_integrations_marketplace_app_path(@extension['name'])
    elsif is_iframe_app?(@extension)
      if !@install_status["installed"]
        admin_marketplace_installed_extensions_iframe_configs_path(@extension['extension_id'],
          @extension['version_id']) + '?' + configs_url_params(@extension, @install_status)
      else
        params_hash = { version_id: @extension['version_id'] }
        params_hash.merge!({installed_version: installed_version.first}) if !latest_installed?
        "#{admin_marketplace_installed_extensions_reinstall_path(@extension['extension_id'])}?#{params_hash.to_query}"
      end
    elsif is_oauth_app?(@extension)
      if has_oauth_iparams?
        admin_marketplace_installed_extensions_new_oauth_iparams_path(@extension['extension_id'], 
          @extension['version_id']) + '?' + configs_url_params(@extension,@install_status,true)
      else
        admin_marketplace_installed_extensions_oauth_install_path(@extension['extension_id'], @extension['version_id'])
      end
    else
      url_params = configs_url_params(@extension,@install_status)
      admin_marketplace_installed_extensions_new_configs_path(@extension['extension_id'],
        @extension['version_id']) + '?' + url_params
    end
  end

  def install_btn_text
    return t('marketplace.visit_site_to_install') if is_external_app?
    if installed?
      return t('marketplace.installed') if is_ni? || latest_installed?
      return t('marketplace.update')
    end
    return t('marketplace.install')
  end

  def install_btn_class
    if installed? && (is_ni? || latest_installed?)
      "disabled"
    elsif is_iframe_app?(@extension)
      if installed? && !latest_installed?
        "install-btn"
      else
        "install-iframe-settings"
      end
    elsif is_oauth_app?(@extension)
      has_oauth_iparams? ? "oauth-iparams-btn" : "install-oauth-btn"
    else
      "install-form-btn"
    end
  end


  def install_btn(extension, install_status, is_oauth_app)
    @extension = extension
    @install_status = install_status
    @is_oauth_app = is_oauth_app
    ( paid_app? && !@install_status['installed'] && !addon_added_to_subscription? ) ? generate_buy_app_btn : generate_install_btn
  end

  def generate_buy_app_btn
    _btn = ""
    if current_account.subscription.trial?
      _btn << %(<p class="trial_info"> #{t('marketplace.paid_apps_trial_info')} </p>)
    else
      _btn << %(<a class="btn btn-default btn-primary buy-app" 
                data-url="#{payment_info_admin_marketplace_extensions_path(@extension['extension_id'])}" 
                data-install-url="#{install_url}" >
                <p class="buy-app-btn"> #{t('marketplace.buy_app')} </p>
                <p class="app-price"> #{t('marketplace.app_price', :price => format_amount(addon_details['price'], addon_details['currency_code']), :addon_type => addon_type)} </p>
                </a>)
      if @is_oauth_app
      _btn << link_to(install_btn_text, '#', 'data-url' => oauth_settings_url,
             :class => "btn btn-default btn-primary install-app hide install-form-btn")
      end
    end
    _btn
  end

  def generate_install_btn
    _btn = ""
    if is_external_app?
      _btn << %(<a href="#{install_url}" class="btn btn-default btn-primary install-app" 
                target='_blank' rel="noreferrer"> #{install_btn_text} </a>)
    elsif !@install_status['installed'] && is_ni?
      _btn = ni_install_btn
    elsif is_iframe_app?(@extension) && @install_status["installed"]
      _btn << %(<a class="btn btn-default btn-primary install-app #{install_btn_class}" 
                data-method="put" data-url="#{install_url}"> #{install_btn_text} </a>)
    elsif @is_oauth_app
      _btn << link_to(install_btn_text, '#', 'data-url' => install_url, :id => 'oauth_link',
              :class => "btn btn-default btn-primary install-app #{install_btn_class}")
      _btn << link_to(install_btn_text, '#', 'data-url' => oauth_settings_url,
              :class => "btn btn-default btn-primary install-app hide install-form-btn")
    else
      _btn << link_to(install_btn_text, '#', 'data-url' => install_url,
              :class => "btn btn-default btn-primary install-app #{install_btn_class}")
    end
    _btn.html_safe
  end


  def ni_install_btn
    _btn = ""
    if @extension['name'] == "#{Integrations::Constants::APP_NAMES[:slack]}-freshservice"
      _btn << %(<form id="nativeapp-form" action="#{install_url}" method="post"> </form>)
      _btn << %(
        <a href="javascript:;" onclick="parentNode.submit();" class="install-app #{ni_install_btn_class}"><img alt="Add to Slack" src="https://platform.slack-edge.com/img/add_to_slack.png" style="padding-top: 10px;padding-left: 10px;width: 139px; height: 40px;"></a>
      )
    else
      _btn << link_to(install_btn_text, install_url, :method => :post,
              :class => "btn btn-default btn-primary install-app #{ni_install_btn_class}").html_safe
    end
    _btn
  end

  def ni_install_btn_class
    @install_status['installed'] ? "disabled" : "nativeapp"
  end

  def configs_url_params(extension, install_status, is_oauth_app = false)
    {}.tap do |url_params|
      url_params[:type] = params[:type]
      url_params[:category_id] = params[:category_id] if params[:category_id]
      url_params[:installation_type] = install_status['installed'] ? 'upgrade' : 'install'
      url_params[:display_name] = extension['display_name']
      url_params[:installed_version] = installed_version.first if installed? && !latest_installed?
      url_params[:is_oauth_app] = is_oauth_app if is_oauth_app
    end.to_query
  end


  def oauth_settings_url
    url_params = configs_url_params(@extension,@install_status,true)
    if(installed? && latest_installed?)
      settings_url = admin_marketplace_installed_extensions_edit_configs_path(@extension['extension_id'],
      @extension['version_id'])
    else
      settings_url = admin_marketplace_installed_extensions_new_configs_path(@extension['extension_id'],
      @extension['version_id'])
    end
    settings_url = settings_url + '?' + url_params
  end

  
  def category_url(category)
    category_params = { 
                        :type => params[:type],
                        :category_id => category['id']
                      }
    admin_marketplace_extensions_path + '?' + category_params.to_query
  end

  def category_name(categories)
    params[:category_id] ? categories.find {|x| x['id'] == params[:category_id].to_i}['name'] : t('marketplace.all_apps')
  end

  def search_placeholder
    (User.current && User.current.language != I18n.default_locale.to_s) ? 
      t('marketplace.search_language_warning') : t('marketplace.search')
  end

  def third_party_developer?
    !is_external_app? && @extension['account'].downcase != Marketplace::Constants::DEVELOPED_BY_FRESHSERVICE
  end

  def app_gallery_params
    {}.tap do |app_gallery_params| 
      app_gallery_params[:type] = params[:type]
      app_gallery_params[:sort_by] = Marketplace::Constants::EXTENSION_SORT_TYPES
    end.to_query                                      
  end

  def pricing_state(extension)
    extension['pricing'] == "true" ? true : false
  end

  def installed?
    @install_status['installed']
  end

  def installed_version
    @install_status['installed_versions']
  end

  def latest_installed?
    @install_status['installed_versions'].include?(@extension['version_id'])
  end
end
