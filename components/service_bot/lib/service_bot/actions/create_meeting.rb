# frozen_string_literal: true

module ServiceBot
  module Actions
    class CreateMeeting
      include IntegrationServices::Services::Freshconnect::Auth
      def initialize(params)
        @account = Account.current
        @tool = params[:tool]
        @title = params[:title]
        @invitee_emails = params[:invitee_emails]
        @start_date_time = params[:start_date_time] || DateTime.now
        @end_date_time = params[:end_date_time] || ''
        @act_as = params[:act_as] || 'bot'
      end

      def call
        http_call
      end

      private

      def http_call
        # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=COL&title=API+Documentation#APIDocumentation-Create
        VirtualAgent::FreshconnectProxy.new(
          request_method: :post,
          url: url,
          headers: headers,
          body: body,
          handler_type: :freshconnect
        ).call
      end

      def url
        ServiceBot::Collaboration::Constants::CREATE_MEETING_URL
      end

      def body
        {
          additional_data: {
            start_date_time: @start_date_time,
            end_date_time: @end_date_time
          },
          invitees: @invitee_emails,
          act_as: @act_as,
          title: @title,
          realm: @tool
        }
      end

      def jwt_payload
        {
          "product": ServiceBot::Collaboration::Constants::FRESHSERVICE,
          "product_account_id": @account.id,
          "user_email": User.current.email,
          "exp": ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          "is_server": true
        }
      end
    end
  end
end
