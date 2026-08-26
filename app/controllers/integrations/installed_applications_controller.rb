class Integrations::InstalledApplicationsController < Admin::AdminController

  class VersionDetectionError < StandardError; end

  include Integrations::AppsUtil
  include Integrations::Constants
  include Integrations::Slack::SlackConfigurationsUtil
  include Integrations::GoogleAccountsHelper
  include HashUtil
  helper Integrations::GoogleAccountsHelper
  include Integrations::IntegrationErrors
  include Integrations::Marketplace::LayoutHelper

  before_action :strip_slash, only: [:install, :update]
  before_action :load_object
  before_action :set_auth_key, only: [:install, :update]
  # before_action :check_jira_authenticity, :only => [:install, :update]
  before_action :docusign_authenticity, only: [:install, :update]
  before_action :check_barcode_text_values, only: [:install, :update]


  def install 
  # also updates
    Rails.logger.debug "Installing application with id "+params[:id]
    begin
      successful = @installed_application.save!
      if successful
        if @installing_application.name == APP_NAMES[:google_contacts] || @installing_application.name == APP_NAMES[:"chrome-connector"]
          Rails.logger.info "Redirecting to #{@installing_application.name} oauth."
          if current_account.freshid_org_v2_enabled?
            redirect_to "/integrations/applications?redirect_url=#{oauth2_url(@installed_application)}"
            return
          end
          redirect_to "#{oauth2_url(@installed_application)}"
          return
        end
        flash[:notice] = t(:'flash.application.install.success')
      else
        flash[:error] = t(:'flash.application.install.error')
      end
    rescue JamfError => e
      flash[:error] = e.message
    rescue VersionDetectionError => e
      flash[:error] = t("integrations.batchbook.detect_error")
    rescue => e
      Rails.logger.error "Problem in installing an application. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      flash[:error] = t(:'flash.application.install.error')
    end
    @installed_app_data = get_required_details_for_analytics_tracking
    redirect_to integrations_applications_path({ analytics_data: @installed_app_data})
  end

  def update
    if @installed_application.blank?
      flash[:error] = t(:'flash.application.not_installed')
    else
      begin
        @installed_application.save!
        flash[:notice] = t(:'flash.application.update.success')
      rescue JamfError => e
        flash[:error] = e.message
      rescue VersionDetectionError => e
        flash[:error] = t("integrations.batchbook.detect_error")
      rescue => e
        Rails.logger.error "Problem in updating an application. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
        flash[:error] = t(:'flash.application.update.error')
      end
    end
    @installed_app_data = get_required_details_for_analytics_tracking
    respond_to do |format|
      format.json do
        render :json => {:status => "Success"}
      end
      format.html do
        redirect_to integrations_applications_path({ analytics_data: @installed_app_data})
      end
    end
  end

  def edit
    if @installed_application.blank?
      flash[:error] = t(:'flash.application.not_installed')
      redirect_to :controller=> 'applications', :action => 'index'
    elsif @installed_application.application.system_app?
      @installing_application = @installed_application.application
      @installed_application.configs_password = '' unless @installed_application.configs_password.blank?
    else
      render "integrations/applications/edit"
    end
  end

  def uninstall
    begin
      success = @installed_application.destroy
      if success
        flash[:notice] = t(:'flash.application.uninstall.success')
      else
        flash[:error] = t(:'flash.application.uninstall.error')
      end
    rescue => e
      Rails.logger.error "Problem in uninstalling an application. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      flash[:error] = t(:'flash.application.uninstall.error')
    end
    redirect_to :controller=> 'applications', :action => 'index', :status => 303
  end

  private

  def check_application_installable
    app = params[:action] == "install" ? @installing_application.name : @installed_application.application.name
  end
  
  # def convert_to_configs_hash(params) #possible dead code
  #   if params[:configs].blank?
  #     {:inputs => {}}
  #   else
  #     params[:configs][:domain] = params[:configs][:domain] + params[:configs][:ghostvalue] unless params[:configs][:ghostvalue].blank? or params[:configs][:domain].blank?
  #     {:inputs => params[:configs].to_hash || {}}
  #   end
  # end

  def load_object
    if params[:action] == "install"
      @installing_application = Integrations::Application.available_apps(current_account.id).find(params[:id])
      @installed_application = current_account.installed_applications.find_by(application_id: @installing_application)
      if @installed_application.blank?
        @installed_application = Integrations::InstalledApplication.new(params[:integrations_installed_application])
        @installed_application.application = @installing_application
        @installed_application.account = current_account
      else
        flash[:error] = t(:'flash.application.already')
        redirect_to :controller=> 'applications', :action => 'index'
      end
    else
      @installed_application = current_account.installed_applications.find(params[:id])
      @installing_application = @installed_application.application
      @channels = channel_name if @installing_application.slack? 
    end

    if @installing_application.name == APP_NAMES[:jira] &&  params["configs"] && params["configs"]["status"]
      params["configs"]["status"]= ActiveSupport::JSON.decode(params["configs"]["status"])
    end  
    @installed_application.set_configs params[:configs]
    @installed_application.set_configs({"OAuth2" => []}) if @installing_application.name == APP_NAMES[:google_contacts] || @installing_application.name == APP_NAMES[:"chrome-connector"]
  end

  def set_auth_key
    if @installing_application.name == APP_NAMES[:jira]
       @installed_application[:configs][:inputs][:auth_key] = digest_hash(params[:configs][:domain]+Time.now.to_s) 
    end
  end
  
  def check_jira_authenticity
    if @installing_application.name == APP_NAMES[:jira]
      begin
        response = Integrations::JiraIssue.new(@installed_application).authenticate
        if(response[:exception])
          flash[:error] = "jira reports the following error : #{response[:error].split(':')[1]}"
          redirect_to :controller=> 'applications', :action => 'index'
        end
      rescue Exception => msg
        if msg.to_s.include?("Exception:")
          msg = msg.to_s.split("Exception:")[1]
        elsif msg.to_s.include?("execution expired")
          msg = "Could not establish connection with your Jira Instance. Please verify the URL and try again"
        end
        flash[:error] = " Jira reports the following error : #{msg}" unless msg.blank?
        redirect_to :controller=> 'applications', :action => 'index'
      end
    end
  end

  def strip_slash
    params[:configs][:domain] = params[:configs][:domain][0..-2] if !params[:configs].blank? and !params[:configs][:domain].blank? and params[:configs][:domain].ends_with?('/')
  end

  # def application_is_slack?
  #   @installing_application.slack?
  # end

  def docusign_authenticity
    if @installing_application.name == APP_NAMES[:docusign]
      @installed_application.configs_integrator_key = AppConfig['docusign'][Rails.env]["key"]
      client_auth_info = {
        :username => @installed_application.configs_username,
        :password => @installed_application.configsdecrypt_password,
        :integrator_key => AppConfig['docusign'][Rails.env]["key"]
      }
      client = DocusignRest::Client.new(client_auth_info)
      response = client.get_account_id
      if response[:error] || (params[:action].eql?("update") && !response[:account_id].eql?(@installed_application.configs_account_id))
        flash[:error] = response[:error] ? "Docusign reports the following error : #{response[:error]}" : "Error in updating the username as it belongs to a different Docusign account. Please disable and re-enable the integration."
        redirect_to :controller=> 'applications', :action => 'index'
      else
        @installed_application.configs_baseurl = response[:base_url]
        @installed_application.configs_account_id = response[:account_id]
      end
    end
  end

  def check_barcode_text_values
    if @installing_application.name == APP_NAMES[:asset_label_designer]
      begin
        JSON.parse(@installed_application.configs[:inputs]["ald_text_values"]) if @installed_application.configs[:inputs]["ald_text_values"].present? 
      rescue JSON::ParserError
        flash[:error] = t(:'integrations.asset_label_designer.invalid_text_error')
        @installed_application.id.present? ? (redirect_to :controller=> 'installed_applications', :action => 'edit', :id => @installed_application.id) : (redirect_to :controller=> 'applications', :action => 'show', :id => @installing_application.id)
      end
    end
  end

  def get_required_details_for_analytics_tracking
    data = {}
    if @installed_application
      application = @installed_application.application
      data = {
        app_name: @installed_application.name,
        extension_id: MarketplaceConfig::MKP_EXTENSION_IDS[application.name],
        type: ::Marketplace::Constants::EXTENSION_TYPE[:ni],
        key: get_corresponding_action_key
      }
    end
    data
  end

  def get_corresponding_action_key
    "App #{params[:action].to_s.titleize} Completed"
  end
end
