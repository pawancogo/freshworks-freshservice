require 'google/api_client'
require 'google/api_client/client_secrets'
require 'google/api_client/auth/installed_app'

class Itil::GoogleUsersImportController < ApplicationController
	include Integrations::OauthHelper
	include Itil::RedisKeys
	include Redis::OthersRedis

	LIST_USERS_ENDPOINT = 'https://admin.googleapis.com/admin/directory/v1/users?'
	
	def index
		unless current_account.requester_import
			fetch_user_emails
		else
			flash[:notice] = t('google_import.running')
			redirect_to itil_requesters_path
		end
	end

	def get_authentication
    	redirect_to construct_authentication_url
	end

	def construct_authentication_url
	    oauth_keys = Integrations::OauthHelper::get_oauth_keys
	    consumer_token = oauth_keys['google_login']['consumer_token']
	    scopes = "&scope=email+profile+https://www.googleapis.com/auth/admin.directory.user.readonly"
	    callback_url = "&redirect_uri=" << oauth_keys['google_login']['callback']
	    state = '&state=mode%3D2'
	    auth_url = "https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=" << consumer_token << callback_url << scopes << state
  	end

	def fetch_user_emails
		redis_key = GOOGLE_OAUTH_TOKEN % {:domain_name => current_account.google_domain}
		@access_token = get_others_redis_key(redis_key)
		@response_hash = []
		@errors = ""
		fetch_with_pagetoken @access_token
	end

	def fetch_with_pagetoken accessToken,pageToken = nil
		params_hash = { 'domain' => "#{current_account.google_domain}",'maxResults' => 500, 'fields' => 'nextPageToken,users'}
		params_hash.merge!('pageToken' => pageToken) unless pageToken.blank?
		begin
			client = Google::APIClient.new(
	 			:application_name => 'Freshservice',
	 			:application_version => '0.0.0.1'
			)
			client.user_agent = client.user_agent.sub("\n","")
			client.authorization.access_token = accessToken
			result = client.execute(
				http_method: 'GET',
  			uri: LIST_USERS_ENDPOINT,
				parameters: params_hash
			)
			construct_reponse_hash result.response.body #non-parsed response
			unless JSON.parse(result.response.body)['nextPageToken'].blank?
				fetch_with_pagetoken accessToken,JSON.parse(result.response.body)['nextPageToken']
			else
				parse_response @response_hash 
			end
		rescue => e
			@user_emails = Hash.new
			NewRelic::Agent.notice_error(e)
		end
	end

	def construct_reponse_hash response
		if JSON.parse(response)['error']
			@errors = JSON.parse(response)['error']['errors'][0]['message']
		else
			@response_hash.concat(JSON.parse(response)['users'])
		end
	end

	def parse_response response 
		@user_emails = Hash.new
		return @errors unless @errors.blank?
		response.each do |user|
			@user_emails[user['emails'][0]['address']] = user['name']['fullName']
		end
		# user_emails hash will be constructed as below
		# @user_emails = [{'admin' => 'admin@freshdesk.com'},{ 'mail' => 'mail@freshdesk.com'},{'karthick' => 'karthickbabu@freshdesk.com'}]
	end
	
	def import_users
		SidekiqWorker.enqueue(Import::ImportGoogleUsers, {account_id: current_account.id,
                            params: params[:user].map(&:to_h), email: current_user.email })
		current_account.create_requester_import({:status => 1})
		flash[:notice] = t('google_import.started')
		redirect_to itil_requesters_path
	end

end

