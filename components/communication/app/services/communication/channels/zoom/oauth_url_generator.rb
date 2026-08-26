# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class OauthUrlGenerator
        include ZoomConstants

        def initialize(request_id:, host:, redirect_url: nil)
          @request_id = request_id
          @host = host
          @redirect_url = redirect_url
        end

        def call
          "#{zoom_oauth}?response_type=code&client_id=#{client_id}&redirect_uri=#{callback}&state=#{state}"
        end

        private

        attr_reader :request_id, :host, :redirect_url

        def zoom_oauth
          SERVICE_BOT_CONFIG[:zoom][:oauth_url]
        end

        def client_id
          SERVICE_BOT_CONFIG[:zoom][:app_id]
        end

        def callback
          "#{SERVICE_BOT_CONFIG[:zoom][:oauth_callback]}#{ENDPOINTS[:collab_callback]}"
        end

        def state
          IntegrationServices::Services::Freshchannel::InstallTokenGenerator.new(params: {
            channel_type: 'zoom',
            installation_url: installation_url,
            redirect_url: redirect_url_with_fallback,
            request_id: request_id,
            domain: Account.current.full_domain
          }).call
        end

        def installation_url
          "#{SERVICE_BOT_CONFIG[:zoom][:host]}#{ENDPOINTS[:install_token]}"
        end

        def redirect_url_with_fallback
          "https://#{host}#{ENDPOINTS[:fs_callback]}"
        end
      end
    end
  end
end
