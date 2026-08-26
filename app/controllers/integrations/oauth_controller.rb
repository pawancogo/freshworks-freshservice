class Integrations::OauthController < Admin::AdminController

  include Integrations::Constants
   
	skip_before_action :check_session

	def install
	  configs = get_oauth_configs
	  if AGENT_APPS.include?(self.class::APP_NAME)
	  	@installed_app.save!
	  	Integrations::UserCredential.add_or_update(@installed_app, current_user.id, configs)
	  else 
	    @installed_app.configs[:inputs].merge!(configs)
      @installed_app.save!
    end
    flash[:notice] = t(:'flash.application.install.success')
	end

	def update
    begin
      @installed_app.save!
      flash[:notice] = t(:'flash.application.update.success')
    rescue => e
      handle_error(e)
    end
    redirect_to integrations_applications_path
  end

  private
  	def load_installed_app
  		@installed_app = current_account.installed_app_data(self.class::APP_NAME)
  		if @installed_app.blank?
    		flash[:error] = t("integrations.#{self.class::APP_NAME}.message.no_app_found")
    		redirect_to integrations_applications_path and return
  		end
	  end

  	def build_installed_app
  		@application = Integrations::Application.find_by(name: self.class::APP_NAME)
  		@installed_app = current_account.installed_applications.build(:application => @application)
  		@installed_app.configs = { :inputs => {} }
  	end

  	def get_oauth_configs(delete = true)
  		key_options = { :account_id => current_account.id, :provider => self.class::APP_NAME}
  		if AGENT_APPS.include?(self.class::APP_NAME)
  			redis_key = Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH
  			key_options[:user_id] = current_user.id
  		else
  			redis_key = Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH
  		end
    	kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(redis_key, key_options))
    	kv_store.group = :integration
	   	configs = kv_store.get_key
	    raise "Oauth token is nil" if configs.nil?
	    kv_store.remove_key if delete
	    JSON.parse(configs)
  	end

  	def verify_user_credential
      @user_credential = current_user.user_credentials.find_by(installed_application_id: @installed_app.id)
      unless @user_credential
      	respond_to do |format|
          format.json { render :json => { :error_message => t("integrations.#{self.class::APP_NAME}.message.user_credential_missing"), :error => true, :error_type => :missing_credential} and return }
        	format.html { 
           		flash[:notice] = t("integrations.#{self.class::APP_NAME}.message.user_credential_missing")
           		redirect_back(fallback_location: root_path) and return
      		}	
        end
      end
    end

  	def handle_error(error)
  		Rails.logger.error "Something went wrong while configuring integration ( #{error})"
    	NewRelic::Agent.notice_error(error)
    	flash[:error] = t("flash.application.#{params[:action]}.error")
  	end
end