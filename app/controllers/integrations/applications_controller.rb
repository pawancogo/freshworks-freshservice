class Integrations::ApplicationsController < Admin::AdminController

  include GlobalOnlyModuleValidationConcern
  include Integrations::AppsUtil
  include Integrations::SalesforceUtil
  include Integrations::OauthHelper
  include Marketplace::ApiHelper
  include Integrations::Marketplace::LayoutHelper

  before_action :clear_installed_mkp_apps_cache, only: [:index]
  before_action :load_object, only: [:show]
  before_action :handle_google_contacts, only: [:oauth_install]
  before_action :load_installed_application, only: [:edit, :update, :destroy]

  def index
    installed_extensions = installed_mkp_apps(:integrations_list)
    @installed_mkp_apps = installed_extensions[:installed_mkp_apps]
    @installed_custom_apps = installed_extensions[:installed_custom_apps]
    @custom_applications = Integrations::Application.freshplugs(current_account)
  end

  def feature_request
    if params["message"]
      CustomMailer.post({from: current_user.email,
                       to: Freshservice::Support.email,
                       subject: t('integrations.app_feedback.subject'),
                       content: t('integrations.app_feedback.content',
                       :name => current_user.name,
                       plan: current_account.subscription_from_cache.subscription_plan.display_name,
                       :message => params["message"],
                       :mrr => current_account.subscription.cmrr)}).deliver_custom 
      render :json => {'status_code' => '200'}.to_json
    end
  end

  def oauth_install
    key_options = { :account_id => current_account.id, :provider => params['id']}
    kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options))
    kv_store.group = :integration
    app_config = kv_store.get_key
    if app_config.blank?
      Rails.logger.debug "Refresh Access token as this is Edit ::#{params['id']}"
      @installed_app = current_account.installed_app_data(params['id'])
       #added for edit option as there won't be any redis store while editing.
      access_token = get_oauth2_access_token(@installed_app.application.oauth_provider, @installed_app.configs[:inputs]['refresh_token'],params['id']) 
      oauth_token= access_token.token
      @installed_app[:configs][:inputs]['oauth_token'] = access_token.token
      @installed_app.save #updating the installed app with new token
      app_config = @installed_app.configs[:inputs].to_json if @installed_app.application.options[:pre_install]
    end
  	begin
  		unless app_config.blank?
  		  config_hash = JSON.parse(app_config)
  			app_name = config_hash["app_name"]
  			config_hash.delete("app_name")
        app_name = params['id'] if app_name.blank?
		    installed_application = Integrations::Application.install_or_update(app_name, current_account.id, config_hash)
		    flash[:notice] = t(:'flash.application.install.success') if installed_application
		    kv_store.remove_key
        if (installed_application.application.name == Integrations::Constants::APP_NAMES[:quickbooks])
          redirect_to integrations_quickbooks_render_success_path and return
        end
        if(installed_application.application.options[:configurable])
          redirect_to edit_integrations_installed_application_path(installed_application)
          return
        end
	    end	
  	rescue Exception => msg
      Rails.logger.debug "Something went wrong while configuring an installed application ( #{msg})"
      Rails.logger.debug msg.backtrace.join("\n") #added trace as we need logs on exception!!!
      flash[:error] = t(:'flash.application.install.error')
  	end
    redirect_to :controller=> 'applications', :action => 'index'
  end

  private
    def load_object
     @installing_application = Integrations::Application.available_apps(current_account).find(params[:id])
    end

    def handle_google_contacts
      if params['id'] == "google_contacts"
        key_options = { :account_id => @current_account.id, :provider => params['id']}
        kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options))
        kv_store.group = :integration
        app_config = kv_store.get_key
        config_hash = JSON.parse(app_config)
        user_info = config_hash['info']
        unless user_info.blank?
          if config_hash['origin'].blank? || config_hash['origin'].include?("integrations") 
            Rails.logger.error "The session variable to omniauth is not preserved or not set properly."
            @omniauth_origin = "install"
          end
          @google_account = Integrations::GoogleAccount.new
          if Integrations::GoogleAccount.account_exist?(@current_account.id, Integrations::Constants::APP_NAMES[:google_contacts], user_info["email"]) && @omniauth_origin == "install"
            Rails.logger.error "As already an account has been configured can not configure one more account."
            flash[:error] = t("integrations.google_contacts.already_exist")
            redirect_to edit_integrations_installed_application_path(config_hash["iapp_id"]) 
          else
            @existing_google_accounts = Integrations::GoogleAccount.where(:account_id => @current_account.id)
            @google_account.account = @current_account #should it be account object or account.id ?
            @google_account.token = config_hash['oauth_token']
            @google_account.secret = config_hash['refresh_token']
            @google_account.name = user_info["name"]
            @google_account.email = user_info["email"]
            @google_account.installed_application = Integrations::InstalledApplication.find(config_hash["iapp_id"])
            @google_account.sync_group_name = "#{AppConfig['app_name']} Contacts"
            Rails.logger.debug "@google_account details #{@google_account.inspect} existing_google_accounts #{@existing_google_accounts.inspect}"
            @google_groups = @google_account.fetch_all_google_groups(true)
            # Reuse the group id, if the group with same name already exist.
            @google_groups.each { |g_group|
              @google_account.sync_group_id = g_group.group_id if g_group.name == @google_account.sync_group_name
            }
            render "integrations/google_accounts/edit"
          end
        end
      end
    end

    def clear_installed_mkp_apps_cache
      installed_mkp_apps_v2_key = MemcacheKeys.key(:installed_mkp_apps_v2, current_account.id)
      MemcacheKeys.delete_from_cache(installed_mkp_apps_v2_key)
    end
end
