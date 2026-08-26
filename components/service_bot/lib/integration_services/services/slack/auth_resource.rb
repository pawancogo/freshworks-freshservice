module IntegrationServices::Services
  module Slack
    class AuthResource < SlackResource

      def test
        url = "#{server_url}/auth.test?token=#{slack_token}"
        response = http_get(url)
        process_response(response, 200) do |json_response|
          return json_response
        end
      end

    end
  end
end
