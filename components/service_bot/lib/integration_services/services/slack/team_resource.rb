module IntegrationServices::Services
  module Slack
    class TeamResource < SlackResource

    	def info
	    	url = "#{server_url}/team.info?token=#{slack_token}"
        response = http_get(url)
        process_response(response, 200) do |json_response|
          return json_response["team"]
        end
    	end
      
    end
  end
end
