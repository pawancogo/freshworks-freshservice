# frozen_string_literal: true

module IntegrationServices
  module Services
    module ServiceBot
      class GchatOauthUrlGenerator
        CHANNEL_TYPE = 'GCHAT'

        def initialize(request:, params:, consent_bypass: false)
          @account = Account.current
          @request = request
          @params = params
          @consent_bypass = consent_bypass
        end

        def call
          store_states
          # Get install_url from Freshchannel response
          freshchannel_response = get_install_url_from_freshchannel
          freshchannel_response['install_url']
        end

        private

        def store_states
          features = @params[:features].to_s.split(',').map(&:to_sym)
          BaseRedis::set_key_and_expiry(::ServiceBot::Gchat::InstallationConfigs.states_key, {
            virtual_agent: features.include?(:virtual_agent),
            upgrade_available: @params[:app_upgrade].present?
          }.to_json,
          15.minutes.to_i
          )
        end

        def get_install_url_from_freshchannel
          # Call Freshchannel with 'with=install_url' query parameter
          response = VirtualAgent::FreshchannelProxy.new(
            request_method: :post,
            url: installation_url,
            headers: headers,
            body: payload,
            params: { with: 'install_url' },
            handler_type: :freshchannel
          ).call

          response.body
        end

        def installation_url
          "#{SERVICE_BOT_CONFIG[:gchat][:install_token_host]}/api/v2/oauth/install_token"
        end

        def headers
          {
            'ACCOUNT_ID' => @account.id,
            'ORGANISATION_ID' => @account.organisation_from_cache&.org_uid,
            'AUTHORIZATION' => SERVICE_BOT_CONFIG[:gchat][:authorization],
            'RequestId' => @request.uuid,
            'Content-Type' => 'application/json'
          }
        end

        def payload
          {
            'version' => ::ServiceBot.gchat_install_version,
            'installer_email_id' => User.current.email,
            'provider_unique_id' => SERVICE_BOT_CONFIG[:gchat][:app_id],
            'channel_type' => CHANNEL_TYPE,
            'domain' => @account.full_domain,
            'account_name' => @account.name,
            'cname' => portal.portal_url.to_s,
            'contact_email' => User.current.email,
            'redirect_url' => redirect_url,
            'pod' => pod,
            'is_msp' => @account.msp_enabled?,
            'is_admin' => User.current.privilege?(:admin_tasks),
            'create_channel' => create_channel?
          }
        end

        def redirect_url
          @params[:redirect_url].presence || "https://#{host}#{SERVICE_BOT_CONFIG[:gchat][:redirect_url]}"
        end

        def create_channel?
          @account.gchat_app.blank?
        rescue StandardError => e
          Rails.logger.error "Error checking GChat app existence for account #{@account.id}: #{e.class} - #{e.message}"
          Rails.logger.error "Backtrace: #{e.backtrace.first}" if e.backtrace.present?
          true
        end

        def pod
          Rails.env.production? ? SERVICE_BOT_CONFIG[:freshchannel][:pod_map][PodConfig['CURRENT_POD']] : dev_pod
        end

        def dev_pod
          SERVICE_BOT_CONFIG[:freshchannel][:share_pod_name].presence || AppConfig[:base_domain][Rails.env]
        end

        def host
          Rails.env.development? ? ngrok_host : @request.host
        end

        def consent_required?
          @consent_required ||= @consent_bypass ? false : User.current.privilege?(:admin_tasks)
        end

        def portal
          @portal ||= @account.main_portal
        end

        # :nocov:
        def ngrok_host
          SERVICE_BOT_CONFIG[:ngrok_host] # Example: 'ee6988a97817.ngrok.io'
        end
        # :nocov:
      end
    end
  end
end
