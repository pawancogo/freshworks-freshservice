module IntegrationServices::Services
  module Slack
    class SlackResource < IntegrationServices::GenericResource
      USER_NAME = AppConfig[:app_name]
      ICON_URL = AssetHelper.cdn_url("itil/freshservice_slack.png")
      OFFSET = 500
      NO_OF_PAGE_LIMIT = 20

      # API -> skipable error messages
      # users.lookupByEmail -> users_not_found, users.info -> user_not_found
      SKIPPABLE_ERRORS = %W(users_not_found user_not_found).freeze

      def faraday_builder(b)
        super
        b.use FaradayMiddleware::FollowRedirects, limit: 3
      end

      def process_response(response, *success_codes, &block)
        if success_codes.include?(response.status) && response.body.present?
          temp_response = parse(response.body)
          yield temp_response if temp_response["ok"]
          if SKIPPABLE_ERRORS.include?(temp_response['error'])
            resp = {}
            yield resp
          end
          error_msg = temp_response['error'] || I18n.t("integrations.missing_error_message", message: temp_response)
          raise RemoteError, "Error message: #{error_msg}", response.status.to_s
        elsif response.status.between?(400, 499)
          error = parse(response.body)
          error_msg = error['error'] || I18n.t("integrations.missing_error_message", message: error)
          raise RemoteError, "Error message: #{error_msg}", response.status.to_s
        else
          raise RemoteError, "Unhandled error: STATUS=#{response.status} BODY=#{response.body}"
        end
      end

      def server_url
        "https://slack.com/api"
      end

      def slack_token
        @slack_token ||= @service.configs["oauth_token"]
      end

      def bot_token
        @bot_token ||= @service.configs["bot_token"]
      end

      def update_page_number_and_cursor(page_number, next_page)
        @page_number = page_number
        @next_page = next_page
      end

      # get_response params method
      # token -> can be agents oauth_token or slacks admin oauth_token
      # api -> Slack API endpoint that needs to be hit
      # root_key -> API json_response's root element
      # channel_type -> custom query param that gets added only for conversations.list only
      def get_response(token, api, root_key, channel_type = nil)
        url = "#{server_url}/#{api}"
        response = OpenTelemetry.tracer_provider.tracer.in_span("integrated_services/services/slack/#{api}/page_#{@page_number}") do
          http_get(url, query_params(token, channel_type))
        end
        process_response(response, 200) do |json_response|
          @page_number += 1
          @next_page = json_response.dig('response_metadata', 'next_cursor')
          return json_response[root_key]
        end
      end

      def query_params(token, channel_type)
        params = {
          token: token,
          limit: OFFSET
        }
        params.merge!(cursor: @next_page) if @next_page.present? && @next_page != 'first_page'
        params.merge!({ types: channel_type, exclude_archived: true }) if channel_type # will be passed for conversations.list api alone
        params
      end
    end
  end
end
