class Integrations::MarketplaceAppsController <  Admin::AdminController
  # Used when MarketplaceFeature is enabled
  INTEGRATION_URL = URI.parse(AppConfig['integrations_url'][Rails.env]).host

  before_action :load_object, only: [:edit, :uninstall]
  before_action :load_application, only: :install
  before_action :check_conditions, only: [:install, :edit]

  def edit
    if marketplace_v2
      url = redirect_url_for_edit
      action = WorkspaceStrategies::Helpers::ServiceBot.fetch(:edit_action, @application)
      response_data = {url: url, action: action }
      respond_to do |format|
        format.json { render json: response_data }
      end && return
    end
    if (@application[:options][:direct_install].blank? || @application[:options][:configurable]) && @application[:options][:no_settings].blank?
      redirect_to edit_integrations_installed_application_path(@installed_application.id, {error: params[:error]}) and return
    elsif @application[:options][:pre_install]
      redirect_to integrations_app_oauth_install_path(@application.name) and return
    elsif @application[:options][:edit_url].present?
      redirect_to @application[:options][:edit_url] and return
    end
    redirect_to integrations_applications_path
  end

  def install
    if marketplace_v2
      result = redirect_url_install
      response_data = {url: result[:url], action: result[:action]}
      respond_to do |format|
        format.json { render json: response_data }
      end && return
    end
    if @application[:options][:direct_install].blank?
      redirect_to integrations_application_path(@application.id) and return
    else
      if @application[:options][:oauth_url]
        auth_url = @application.oauth_url({integration_url: INTEGRATION_URL, account_id: current_account.id, portal_id: current_portal.id, user_id: current_user.id, full_domain: current_portal.host, protocol: current_portal.ssl_enabled? ? 'https' : 'http' },
                                          @application[:name]
                                          )
        redirect_to auth_url  and return
      elsif @application[:options][:auth_url]
        url = @application[:options][:auth_url]
        redirect_to url and return
      else @application[:options][:uri]
        url = @application[:options][:uri]
        redirect_to url and return
      end
    end
    redirect_to integrations_applications_path
  end

  def uninstall
    if remove_app
      set_servicebot_channel_delete_key
      render :json => ni_details.merge(:status => 200)
    else
      render :json => { :status => :internal_server_error }
    end
  rescue => e
    render :json => { :status => :internal_server_error }
  end

  private

    def load_object
      @installed_application = current_account.installed_app_data(parse_app_name(params[:id]))
      @application = @installed_application.application
    end

    def load_application
      @application = Integrations::Application.find_by(name: parse_app_name(params[:id]))
    end

    def ni_details
      {
        :name => @application.name,
        :ni => true
      }
    end

    # def direct_app_install(dead code)
    #   if current_account.installed_applications.find_by_application_id(@application)
    #     return false
    #   else
    #     begin
    #       @installing_application = Integrations::InstalledApplication.new()
    #       @installing_application.application = @application
    #       @installing_application.account = current_account
    #       @installing_application.save!
    #     rescue => e
    #       Rails.logger.error "Problem in installing an application. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
    #       return false
    #     end
    #   end
    # end

    def check_conditions
      curr_action = params[:action].to_sym
      if @application[:options] && @application[:options][curr_action]
        if @application[:options][curr_action][:deprecated]
          flash[:notice] = I18n.t(@application[:options][curr_action][:deprecated][:notice])
          redirect_to integrations_applications_path
        elsif @application[:options][curr_action][:require_feature]
          unless current_account.features?(@application[:options][curr_action][:require_feature][:feature_name])
            flash[:notice] = I18n.t(@application[:options][curr_action][:require_feature][:notice])
            redirect_to integrations_applications_path
          end
        end
      end
    end

    def parse_app_name app_name
      app_name.gsub(/-freshservice/,'')
    end

    def marketplace_v2
      params['source'].present? && params['source'] == 'marketplace_v2'
    end

  # get redirect url and action for install
  def redirect_url_install
    redirect_url = nil
    action = nil
    if @application[:options][:direct_install].blank?
      redirect_url = integrations_application_path(@application.id).to_s
      action = "auth_form_install"
    else
      result = redirect_url_install_oauth
      redirect_url = result[:url]
      action = result[:action]
    end
    action = "oauth_redirect_install" if sass_app?
    redirect_url = integrations_applications_path if redirect_url.nil?
    {url: redirect_url, action: action}
  end

  def redirect_url_install_oauth
    redirect_url = nil
    action = nil
    if @application[:options][:oauth_url]
      if @application[:name] == Integrations::Constants::APP_NAMES[:cti]
        redirect_url = @application[:options][:oauth_url]
        action = "direct_app_install"
      else
        redirect_url = @application.oauth_url({integration_url: INTEGRATION_URL, account_id: current_account.id, portal_id: current_portal.id, user_id: current_user.id, full_domain: current_portal.host, protocol: current_portal.ssl_enabled? ? "https" : "http" }, @application[:name], true)
        action = "oauth_redirect_install"
      end
    elsif @application[:options][:auth_url]
      redirect_url = @application[:options][:auth_url]
      action = "oauth_redirect_install"
    else
      redirect_url = @application[:options][:uri]
      action = "direct_app_install"
    end
    {url: redirect_url, action: action}
  end

  def sass_app?
    [Integrations::Constants::APP_NAMES[:okta], Integrations::Constants::APP_NAMES[:azure_ad], Integrations::Constants::APP_NAMES[:gsuite]].include? @application.name
  end

  def redirect_url_for_edit
    redirect_url = if (@application[:options][:direct_install].blank? || @application[:options][:configurable]) && @application[:options][:no_settings].blank?
      edit_integrations_installed_application_path(@installed_application.id, {error: params[:error]})
    elsif @application[:options][:pre_install]
      integrations_app_oauth_install_path(@application.name)
    elsif @application[:options][:edit_url].present?
      @application[:options][:edit_url]
    else
      integrations_applications_path
                   end
    redirect_url
  end

  def set_servicebot_channel_delete_key
    BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % {channel_type: parse_app_name(params[:id]), account_id: current_account.id}, Time.now.to_i, 300)
  end

  # Handle uninstallation differently based on tenancy mode:
  # - Single Tenancy: Destroy the entire InstalledApplication record (one tenant per account)
  # - Multi-Tenancy: Remove only the specific bot/tenant from IntegratedResource (multiple tenants per account)
  def remove_app
    if parse_app_name(params[:id]) == 'msteams' && WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?)
      ServiceBot::Msteams::Tenant::Remove.new(params: params).call
      true
    else
      @installed_application.destroy
    end
  end
end
