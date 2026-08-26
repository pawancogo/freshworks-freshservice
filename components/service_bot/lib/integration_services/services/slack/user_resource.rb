module IntegrationServices::Services
  module Slack
    class UserResource < SlackResource
      def list(resp, page_number = @page_number, next_page = @next_page)
        update_page_number_and_cursor(page_number, next_page) if next_page == 'first_page'
        return { "members" => resp } if @next_page.blank? || @page_number >= NO_OF_PAGE_LIMIT
        resp += get_response(slack_token, 'users.list', 'members')
        list(resp)
      end

      def info(slack_user_id)
        url = "#{server_url}/users.info?token=#{slack_token}&user=#{slack_user_id}"
        response = http_get(url)
        process_response(response, 200) do |json_response|
          return json_response["user"]
        end
      end

      def user_by_email(email)
        url = "#{server_url}/users.lookupByEmail?token=#{slack_token}&email=#{email}"
        response = http_get(url)
        process_response(response, 200) do |json_response|
          return json_response['user']
        end
      end
    end
  end
end
