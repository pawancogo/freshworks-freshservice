module IntegrationServices::Services
  module Slack
    class ChannelResource < SlackResource
      def list(channel_type, resp, token, page_number = @page_number, next_page = @next_page)
        update_page_number_and_cursor(page_number, next_page) if next_page == 'first_page'
        return slack_conversations(resp, channel_type) if @next_page.blank? || @page_number >= NO_OF_PAGE_LIMIT
        # For private and public types, admin oauth_token will be used.
        # For im type, specific agents oauth_token will be used.
        token = slack_token unless token
        resp += get_response(token, 'conversations.list', 'channels', channel_type)
        list(channel_type, resp, token)
      end

      private

      def slack_conversations(resp, channel_type)
        resp_list = []
        resp.each do |channel|
          if channel_type == 'im'
            resp_list << { "id" => channel["id"], "user" => "#{channel["user"]}" }
          else !channel['is_shared']
            resp_list << { "name" => "##{channel["name"]}", "id" => channel["id"] }
          end
        end
        resp_list
      end
    end
  end
end
