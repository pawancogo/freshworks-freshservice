class Integrations::YammerController < ApplicationController
	include Integrations::AppsUtil 
	include Itil::RedisKeys
  	include Redis::OthersRedis
	include Helpdesk::Permission::User
	include Integrations::Marketplace::LayoutHelper

	skip_before_action :check_privilege, only: [:callback_yammer, :set_session_and_by_pass_request]
	skip_before_action :determine_pod, only: :callback_yammer

	before_action :load_yammer_client, only: [:set_session_and_by_pass_request, :callback_yammer]
	skip_before_action :select_shard, only: :callback_yammer, raise: false

	

	def install
        r_url =  "#{AppConfig["yammer"][Rails.env]["url"]}#{current_portal.host}&us=#{current_user.email}"
        redirect_to r_url
	end

	def set_session_and_by_pass_request
		session["full_domain"] = params[:origin]
		session["user"] = params[:us]
		auth_url = @yammer_client.webserver_authorization_url
		redirect_to auth_url
	end

	def callback_yammer
		begin
			app_name = "yammer"
			return_host = params[:full_domain] || session['full_domain']
			usr = params[:user] || session['user']
			pod_data = check_pods(return_host)
			if(pod_data && pod_data != PodConfig['CURRENT_POD'])
				eupod_url = "http://#{return_host}/auth/yammer/callback?code=#{params[:code]}&full_domain=#{session['full_domain']}&user=#{session['user']}"
				redirect_to eupod_url
			else
				run_on_shard(return_host) do
					installed_application = @account.installed_applications.with_name(app_name).first
					#credentials = installed_application.user_credentials
					response = @yammer_client.access_token_from_authorization_code(params[:code])
					access_token = JSON.parse(response.body)['access_token']['token']
					unless installed_application
						enable_integration access_token,return_host,usr
					end
				end
			end
	    rescue Exception => msg
	    	Rails.logger.info "exception :::::::::::::: #{msg}"
			flash[:error] = t(:'flash.application.install.error')
	    end
	end

	def enable_integration access_token,return_host,usr
		protocol = @account.url_protocol
		config_hash = {
						'access_token' => "#{access_token}"
					}
		yammer_obj = Yammer::Client.new(:access_token => access_token)
		response = yammer_obj.current_user
		network_name = response.body[:network_name]
		user_obj = @account.users.find_by(email: usr)
        installed_application = Integrations::Application.install_or_update( "yammer", @account.id, build_configs_hash ) 
		Integrations::UserCredential.add_or_update(installed_application, user_obj.id, config_hash)
		flash[:notice] = t(:'flash.application.install.success') if installed_application 
		construct_and_redirect protocol,return_host
	end

	def import_users
		yamr_app = current_account.installed_applications.with_name("yammer").first
		access_token = yamr_app.user_credentials.first.auth_info["access_token"]
		fetch_users access_token
	end

	def import_yammer_users
		SidekiqWorker.enqueue(Import::ImportGoogleUsers, {:account_id => current_account.id, 
                            :params => params[:user], :email => current_user.email })
		current_account.create_requester_import({:status => 1})
		flash[:notice] = t('google_import.started')
		redirect_to integrations_applications_path
	end
	
	private

	#method to check for region 
	def check_pods return_host #private
		shard = ShardMapping.fetch_by_domain(return_host)
		shard.try :pod_info
	end

	def load_yammer_client #private
		yammer_keys = AppConfig["yammer"][Rails.env]
		@y_clientid = yammer_keys["client_id"]
		@y_clientsecret = yammer_keys["client_secret"]
		@yammer_client = Yammer::OAuth2Client.new(@y_clientid,@y_clientsecret)
	end
	
	def construct_and_redirect protocol,host
		url = "#{protocol}://#{host}/yammer/import"
		redirect_to url
	end

	def construct_user_obj response
		@user_emails = Hash.new
		response.each do |user|
			@user_emails[user[:contact][:email_addresses][0][:address]] = user[:full_name]
		end
	end

	def fetch_users access_token
		yammer_obj = Yammer::Client.new(:access_token => access_token)
		yammer_user = yammer_obj.current_user
		construct_user_obj yammer_obj.all_users.body
	end

	def run_on_shard(return_host)
		Sharding.select_shard_of(return_host) do 
			@account = Account.find_by(full_domain: return_host).make_current
			yield
		end
	end

	def build_configs_hash
		configs = {
			#'sync_tags' => params["configs"]["fetch"],
			#'tag_id' => params["configs"]["tag_id"],
			'clientid' => @y_clientid,
			'clientsecret' => @y_clientsecret 
		}
	end
end
