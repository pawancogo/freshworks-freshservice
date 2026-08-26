# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class BaseService
        class CollabError < StandardError; end
        include ZoomConstants

        def initialize(params)
          @params = params
        end

        private

        attr_reader :params

        # return format is (response, http_status)
        def http_call
          return installation_incomplete_response unless zoom_application && channel_id
          @response = VirtualAgent::FreshchannelProxy.new(**proxy_params).call
          raise CollabError.new({ status: @response.status, response: @response.body }) unless @response.status == 200
          return @response.body.symbolize_keys!, :ok
        rescue Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError
          Rails.logger.error('Freshchannel wrt CreateMeetingService is currently down')
          service_unavailable_response
        rescue CollabError => e
          Rails.logger.error("Error while requesting collab: Response Status: #{@response.status}, Response Body: #{@response.body}, Exception: #{e.message}")
          return unauthorized_response if unauthorized_user?
          service_unavailable_response # any other errors
        end

        def proxy_params
          {
            request_method: :post,
            url: url,
            headers: headers,
            body: payload,
            params: params,
            handler_type: :freshchannel
          }
        end

        def headers
          {
            'ACCOUNT_ID' => Account.current.id,
            'ORGANISATION_ID' => Account.current.organisation_from_cache&.org_uid,
            'AUTHORIZATION' => SERVICE_BOT_CONFIG[:zoom][:authorization],
            'RequestId' => params[:request_id],
            'Content-Type' => 'application/json'
          }
        end

        def channel_id
          @_channel_id ||= zoom_application.configs.dig(:inputs, :channel_id)
        end

        def url
          raise NotImplementedError
        end

        def payload
          raise NotImplementedError
        end

        def zoom_application
          @_zoom_application ||= Account.current.installed_apps_from_cache[:zoom]
        end

        def unauthorized_user?
          @response.status.eql?(404) && @response.body['MESSAGE'].eql?('USER_NOT_FOUND')
        end

        def unauthorized_response
          return { error: :user_not_found_in_zoom }, :unauthorized
        end

        def installation_incomplete_response
          return { error: :installation_incomplete }, :unprocessable_entity
        end

        def service_unavailable_response
          return { error: :service_down }, :service_unavailable
        end
      end
    end
  end
end
