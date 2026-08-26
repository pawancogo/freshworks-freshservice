module IntegrationServices::Services
  module Slack
    class ImResource < SlackResource
      def history token
        channel = @service.payload[:act_hash][:channel_id]
        last_message_time = @service.payload[:act_hash][:time]
        url = "#{server_url}/conversations.history"
        fetch_time = Time.now
        time_limit = fetch_time - 3.days
        while time_limit < fetch_time
          fetch_time = fetch_time - 1.hour
          response = http_get(url, { token: token, channel: channel, latest: last_message_time, oldest: fetch_time.to_i, limit: 200, inclusive: 1 })
          process_response(response, 200) do |json_response|
            break if json_response["messages"].empty?
            return json_response["messages"].reverse
          end
        end
      end

      def open user_id
        url = "#{server_url}/conversations.open"
        im_response = http_get(url, token: bot_token.presence || slack_token, users: user_id)
        process_response(im_response, 200) do |json_response|
          return json_response["channel"]["id"]
        end
      end
    end
  end
end
