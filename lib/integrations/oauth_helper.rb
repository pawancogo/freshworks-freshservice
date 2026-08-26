module Integrations::OauthHelper

  	def get_oauth2_access_token(provider, refresh_token, app_name)
      oauth_s = Integrations::OauthHelper.get_oauth_keys(provider, app_name)
      oauth_options = Integrations::OauthHelper.get_oauth_options(provider) || {}
      client = OAuth2::Client.new oauth_s["consumer_token"], oauth_s["consumer_secret"], oauth_options
      token_hash = { :refresh_token => refresh_token, :client_options => oauth_options, :header_format => header_format(app_name)}
      access_token = OAuth2::AccessToken.from_hash(client, token_hash)
      access_token.refresh! 
    end

    def get_oauth_access_token(oauth_token, oauth_token_secret)
      oauth_s = Integrations::OauthHelper.get_oauth_keys('google')
      oauth_options = Integrations::OauthHelper.get_oauth_options('google')
      consumer = OAuth::Consumer.new(oauth_s["consumer_token"], oauth_s["consumer_secret"], oauth_options)
      # now create the access token object from passed values
      token_hash = { :oauth_token => oauth_token,
                     :oauth_token_secret => oauth_token_secret
                   }
      access_token = OAuth::AccessToken.from_hash(consumer, token_hash )
      return access_token
    end

    def get_oauth1_response(params)
      oauth_options = Integrations::OauthHelper.get_oauth_options(params[:app_name])
      oauth_keys = Integrations::OauthHelper.get_oauth_keys(params[:app_name])
      consumer = OAuth::Consumer.new(oauth_keys['consumer_token'], oauth_keys['consumer_secret'], oauth_options)
      installed_app = params[:installed_app] || Account.current.installed_app_data(params[:app_name])
      access_token = OAuth::AccessToken.new(consumer, installed_app.configs[:inputs]["oauth_token"], installed_app.configs[:inputs]["oauth_token_secret"])
      return consumer.request(params[:method], params[:url], access_token, {}, params[:body], params[:headers])
    end

    def self.get_oauth_options(provider)
      @config = File.join(Rails.root, 'config', 'oauth_config.yml')
      options_hash = (YAML::load_file @config)['oauth_options'][provider]      
      options_hash.symbolize_keys unless options_hash.blank?
    end

    def self.get_oauth_keys(provider = nil, app_name = nil)
      #### Fetch specific OAuth keys ####
      @config = File.join(Rails.root, 'config', 'oauth_config.yml')
      key_hash = (YAML::load_file @config)[Rails.env]

      if provider.blank?
        key_hash
      else
        if app_name.present? && key_hash[provider] && key_hash[provider]['app_options'].present?
          key_hash[provider]['options'] ||= {}
          key_hash[provider]['options'].merge!(key_hash[provider]['app_options'][app_name])
          key_hash[provider].delete('app_options')

          puts "key_hash: #{key_hash.inspect}\n"
        end
        key_hash[provider] 
      end
    end

    def header_format(app_name)
      return 'Bearer %s' if app_name=='surveymonkey' || app_name=='quickbooks'
      'OAuth %s'
    end

    def self.get_microsoft_user_info(microsoft_provider, refresh_token, microsoft_app_name)
      oauth_keys = Integrations::OauthHelper.get_oauth_keys(microsoft_provider, microsoft_app_name)
      oauth_options = Integrations::OauthHelper.get_oauth_options(microsoft_provider)
      token_request_payload = Integrations::OauthHelper.token_endpoint_options(oauth_keys, refresh_token)
      token_response = Integrations::OauthHelper.get_microsoft_graph_read_token(oauth_options[:token_url], token_request_payload)
      Integrations::OauthHelper.get_microsoft_graph_user_info(token_response['access_token'])
    end

    def refresh_and_store_access_token(installed_application)
      application = installed_application.application
      begin
        old_refresh_token = installed_application.configs[:inputs]['refresh_token']
        oauth_token = installed_application.configs[:inputs]['oauth_token']
        access_token = get_oauth2_access_token(application.oauth_provider, old_refresh_token, application.name)
        if oauth_token != access_token.token || old_refresh_token != access_token.refresh_token
          installed_application.configs[:inputs]['oauth_token'] = access_token.token
          installed_application.configs[:inputs]['refresh_token'] = access_token.refresh_token
          installed_application.save!
          oauth_token = access_token.token
        end
        oauth_token
      rescue => ex
        Rails.logger.error "Error while refreshing access token for #{application.name} app. Error: #{ex.message}\n#{ex.backtrace.join("\n")}"
      end
    end

    private

    def self.get_microsoft_graph_read_token(token_url, token_request_payload)
      token_response = OutlookOauthProxy.new(
        url: token_url,
        body: token_request_payload,
        request_method: :post,
        headers: { content_type: Integrations::Constants::URL_ENCODED },
        handler_type: nil
      ).call
      return token_response.body if token_response.status.eql?(200)
      Rails.logger.error "Error in getting access_token :: code: #{token_response.status} :: response: #{token_response.body}"
      raise TokenInfoError
    end

    def self.get_microsoft_graph_user_info(access_token)
      user_info_response = OutlookOauthProxy.new(
        url: MailboxConstants::GRAPH_ME_ENDPOINT,
        request_method: :get,
        headers: { authorization: "Bearer #{access_token}" },
        handler_type: nil
      ).call
      return user_info_response.body if user_info_response.status.eql?(200)
      Rails.logger.error "Error in getting user info :: code: #{user_info_response.status} :: response: #{user_info_response.body}"
      raise UserInfoError
    end

    def self.token_endpoint_options(oauth_s, refresh_token)
      {
        client_id: oauth_s['consumer_token'],
        client_secret: oauth_s['consumer_secret'],
        scope: MailboxConstants::GRAPH_USER_READ_SCOPE,
        refresh_token: refresh_token,
        grant_type: MailboxConstants::REFRESH_TOKEN
      }
    end

    class TokenInfoError < StandardError
    end

    class UserInfoError < StandardError
    end
end