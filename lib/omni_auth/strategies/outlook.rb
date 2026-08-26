# frozen_string_literal: true

require 'omniauth/strategies/oauth2'

module OmniAuth
  module Strategies
    class Outlook < OmniAuth::Strategies::OAuth2
      option :name, :outlook

      DEFAULT_SCOPE = 'offline_access https://outlook.office.com/User.Read'
      IMAP_AND_SMTP_SCOPE = 'offline_access https://outlook.office.com/User.Read https://outlook.office.com/IMAP.AccessAsUser.All https://outlook.office.com/SMTP.Send'
      SMTP_SCOPE = 'offline_access https://outlook.office.com/User.Read https://outlook.office.com/SMTP.Send'

      MS_GRAPH_SCOPE = %w[offline_access User.Read].freeze
      MS_GRAPH_MAIL_RECEIVE_SCOPE = %w[Mail.Read Mail.Read.Shared].freeze
      MS_GRAPH_MAIL_EDIT_SCOPE = %w[Mail.ReadWrite Mail.ReadWrite.Shared].freeze
      MS_GRAPH_MAIL_SEND_SCOPE = %w[Mail.Send Mail.Send.Shared].freeze

      option :client_options, site: 'https://login.microsoftonline.com', authorize_url: 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize', token_url: 'https://login.microsoftonline.com/common/oauth2/v2.0/token'

      option :provider_ignores_state, true

      option :authorize_options, [:scope, :redirect_uri]

      uid { raw_info['Id'] }

      extra do
        {
          raw_info: raw_info
        }
      end

      info do
        {
          email: raw_info['userPrincipalName'],
          name: raw_info['displayName']
        }
      end

      def raw_info
        @raw_info ||= Integrations::OauthHelper.get_microsoft_user_info('outlook', access_token.refresh_token, 'outlook')
      end

      def authorize_params
        super.tap do |params|
          config = request.params['scope']
          connection_type = request.params['connection_type'].to_s
          if config.eql?('incoming_and_outgoing')
            params[:scope] = (connection_type == MailboxConstants::MS_GRAPH) ? ((MS_GRAPH_SCOPE + MS_GRAPH_MAIL_RECEIVE_SCOPE + MS_GRAPH_MAIL_EDIT_SCOPE + MS_GRAPH_MAIL_SEND_SCOPE).join(' ')) : IMAP_AND_SMTP_SCOPE
          elsif config.eql?('outgoing_only')
            params[:scope] = (connection_type == MailboxConstants::MS_GRAPH) ? ((MS_GRAPH_SCOPE + MS_GRAPH_MAIL_SEND_SCOPE).join(' ')) : SMTP_SCOPE
          else
            params[:scope] = DEFAULT_SCOPE
          end
          # fallback logic in case if request referer is nil
          if request.referer.present?
            referer_uri = URI(request.referer)
            origin = "#{referer_uri.scheme}://#{referer_uri.host}"
          else
            origin = request.params['host']
          end
          session[:return_to] = "#{origin}#{request.params['path']}?scope=#{config}&reply_email=#{request.params['reply_email']}"
          session[:return_to] += "&connection_type=#{connection_type}" if connection_type.present?
        end
      end

      private

      def callback_url
        options[:redirect_uri] || "#{full_host}#{script_name}#{callback_path}"
      end
    end
  end
end
