module IntegrationServices::Services
  class SlackService < IntegrationServices::Service

    SLACK_USAGE_EVENTS = [:push_to_slack, :slash_command].freeze
    CONVERSATION_TYPES = {
      private: 'private_channel'.freeze,
      public: 'public_channel'.freeze,
      im: 'im'.freeze,
      all: 'private_channel, public_channel, im'.freeze
    }
    NEXT_CURSOR = 'first_page'.freeze
    PAGE_NUMBER = 0

    def self.title
      "Slack_V2".freeze
    end

    def self.slack_usage_events
      SLACK_USAGE_EVENTS
    end

    def receive_channels
      begin
        private_channels = channel_resource.list(CONVERSATION_TYPES[:private], [], nil, PAGE_NUMBER, NEXT_CURSOR)
        public_channels = channel_resource.list(CONVERSATION_TYPES[:public], [], nil, PAGE_NUMBER, NEXT_CURSOR)
        handle_success({ channels: { private: private_channels, public: public_channels } })
      rescue => e
        handle_error(e)
      end
    end

    def receive_history token
      begin
        handle_success({ :history => im_resource.history(token) })
      rescue => e
        handle_error(e)
      end
    end

    def receive_open user_id
      begin
        handle_success({ :open => im_resource.open(user_id)})
      rescue => e
        handle_error(e)
      end

    end

    def receive_test token
      begin
        handle_success({ :test => auth_resource.test(token) })
      rescue => e
        handle_error(e)
      end
    end

    def receive_users_list
      begin
        @users_list ||= handle_success({ users_list: user_resource.list([], PAGE_NUMBER, NEXT_CURSOR) })
      rescue => e
        handle_error(e)
      end
    end

    def receive_post_message body_hash, dm=false
      begin
        handle_success({:post_notice => chat_resource.post_message(body_hash, dm)})
      rescue => e
        handle_error(e)
      end
    end

    def receive_push_to_slack
      if valid_push_to_channel?
        selected_value = @payload[:act_hash][:push_to]
        if selected_value == "dm_agent".freeze
          send_dm
        elsif selected_value == "dm_requester".freeze
          send_dm(true)
        else
          channel_id = @payload[:act_hash][:push_to]
          post_to_channel(channel_id) if channel_id.present?
        end
      end
    end

    def receive_slash_command
      user, user_cred = nil, nil
      channel_id = @payload[:act_hash][:channel_id]
      user_cred = @installed_app.user_credentials.find_by(remote_user_id: slack_user_id)
      if user_cred
        user = user_cred.user
        dm_user = receive_im_user(user_cred.auth_info['oauth_token'], channel_id)
        return nil if dm_user[:error].present?
        requester_info = get_user_info dm_user[:dm_user]
        if requester_info.present?
          requester = Account.current.user_emails.user_for_email(requester_info["profile"]["email"]) || create_fd_user({user_name: requester_info["name"], user_email: requester_info["profile"]["email"]}) 
        end
      end
      create_ticket(user, user_cred, requester) if user.present? && user_cred.present? && requester
    end

    def receive_im_user(token, channel_id)
      begin
        user = get_im_user_id(channel_resource.list(CONVERSATION_TYPES[:im], [], token, PAGE_NUMBER, NEXT_CURSOR), channel_id)
        handle_success({ dm_user: user })
      rescue => e
        handle_error(e)
      end
    end

    def receive_user_info(user_id)
      begin
        handle_success({:user_info => user_resource.info(user_id)})
      rescue => e
        handle_error(e)
      end
    end

    def receive_team_info
      begin
        handle_success({:team_info => team_resource.info})
      rescue => e
        handle_error(e)
      end
    end

    def receive_auth_info
      begin
        handle_success({:auth_info => auth_resource.test})
      rescue => e
        handle_error(e)
      end
    end

    def get_user_details(email)
      begin
        handle_success({ user: user_resource.user_by_email(email) })
      rescue => e
        handle_error(e)
      end
    end

    private

      def channel_resource
        @channel_resource ||= IntegrationServices::Services::Slack::ChannelResource.new(self)
      end

      def im_resource
        @im_resource ||= IntegrationServices::Services::Slack::ImResource.new(self)
      end

      def user_resource
        @user_resource ||= IntegrationServices::Services::Slack::UserResource.new(self)
      end

      def chat_resource
        @chat_resource ||= IntegrationServices::Services::Slack::ChatResource.new(self)
      end

      def auth_resource
        @auth_resource ||= IntegrationServices::Services::Slack::AuthResource.new(self)
      end

      def team_resource
        @team_resource ||= IntegrationServices::Services::Slack::TeamResource.new(self)
      end

      def attachment_formatter
        IntegrationServices::Services::Slack::Formatter::AttachmentFormatter.new(@payload, agent_slack_id, requester_slack_id)
      end

      def message_formatter
        IntegrationServices::Services::Slack::Formatter::MessageFormatter.new(@payload)
      end

      def ticket_processor conversation, users_list, user, requester=nil
        IntegrationServices::Services::Slack::Processor::TicketProcessor.new(@payload, @installed_app, conversation, users_list, user, requester)
      end

      def user_slack_token
        @user_slack_token ||= @payload[:act_hash][:user_slack_token]
      end

      def slack_user_id
        @slack_user_id ||= @payload[:act_hash][:user_id]
      end

      def slack_user_name
        @slack_user_name ||= @payload[:act_hash][:user_name]
      end

      def agent_slack_id
        @agent_slack_id ||= begin
          ticket = @payload[:act_on_object]
          agent_email = ticket.responder.try(:email)
          agent_email.present? ? get_slack_id(agent_email) : nil
        end
      end

      def requester_slack_id
        @requester_slack_id ||= begin
          ticket = @payload[:act_on_object]
          requester_email = ticket.requester.try(:email)
          requester_email.present? ? get_slack_id(requester_email) : nil
        end
      end

      def get_slack_id(email)
        user_response = get_user_details(email)
        (user_response[:error].blank? && user_response[:user]) ? user_response[:user]['id'] : nil
      end

      def get_user
        user, user_cred = nil, nil
        user = Account.current.user_emails.user_for_email(slack_email) || create_fd_user if slack_email.present?
        user_cred = create_or_update_user_cred(user, slack_user_id, {"oauth_token" => user_slack_token}) if user.present?
        { :user => user, :user_cred => user_cred }
      end

      def get_im_user_id(im_list = [], channel_id)
        resp = im_list.detect { |dm| dm['id'] == channel_id }
        raise "Slack : receive_im_user : user_not_found for channel_id: #{channel_id}" unless resp.present?
        resp['user']
      end

      def get_users_list_hash
        @get_users_list_hash ||= begin
          users_list_response = receive_users_list
          return nil if users_list_response[:error].present?
          users_list_response[:users_list]["members"].inject({}) do |hash, member|
              hash[member["id"]] = { :user_name => member["name"], :user_email => member["profile"]["email"] }
              hash
          end
        end
      end

      def slack_email
        @slack_email ||= begin
          result = nil
          users_hash = get_users_list_hash
          return nil if users_hash.blank?
          user_detail = users_hash[slack_user_id].present? ? users_hash[slack_user_id] : nil
          user_detail.present? ? user_detail[:user_email] : nil
        end
      end

      def send_dm requester = false
        dm_user_id = requester ? requester_slack_id : agent_slack_id
        if dm_user_id.present?
          channel = receive_open(dm_user_id)
          if channel[:error].blank?
            channel_id = channel[:open]
            post_to_channel(channel_id, true) if channel_id.present?
          end
        end
      end

      def post_to_channel channel_id, dm=false
        body_hash = {}
        body_hash["channel"] = channel_id
        body_hash["text"] = message_formatter.text
        body_hash["attachments"] = attachment_formatter.attachment
        receive_post_message(body_hash, dm)
      end

      def valid_push_to_channel?
        push_to = @payload[:act_hash][:push_to]
        case push_to
        when "dm_agent", "dm_requester"
            @configs["allow_dm"].present?
        else
          @configs["public_channels"].include?(push_to) || @configs["private_channels"].include?(push_to)
        end
      end

      def get_conversation user, user_cred
        token = user_cred.auth_info["oauth_token"]
        return nil if token.blank?
        history_response = receive_history(token)
        history_response[:error].blank? ? history_response[:history] : nil
      end

      def create_or_update_user_cred user, remote_user_id, params
        user_credential = @installed_app.user_credentials.find_by(user_id: user.id)
        unless user_credential
          user_credential = @installed_app.user_credentials.build
          user_credential.user_id = user.id
          user_credential.account_id = @installed_app.account_id
          user_credential.remote_user_id = remote_user_id
        end
        user_credential.auth_info = params
        user_credential.save!
        user_credential
      end

      def create_ticket user, user_cred, requester = nil
          conversation = get_conversation(user, user_cred)
          users_hash = get_users_list_hash
          if conversation.present? && users_hash.present?
            obj = ticket_processor(conversation, users_hash, user, requester)
            ticket_url = obj.create_ticket
            notify_slash_command_user(user_cred, ticket_url)
          end
      end

      def create_fd_user(userhash = {})
        user_params = {
          name: userhash[:user_name] || slack_user_name,
          email: userhash[:user_email] || slack_email,
          active: true
        }
        UserCreateService.new({ user_params: user_params }).call
      end

      def notify_slash_command_user user_cred, ticket_url
        msg = nil
        if ticket_url.present?
          msg = I18n.t("integrations.slack_v2.message.ticket_success") + " #{ticket_url}"
        else
          msg = I18n.t("integrations.slack_v2.message.ticket_failure")
        end
        body_hash = {}
        body_hash["token"] = user_cred.auth_info["oauth_token"]
        body_hash["channel"] =  @payload[:act_hash][:channel_id]
        body_hash["text"] = msg
        receive_post_message(body_hash)
      end

      def get_user_info user_id
        user = receive_user_info(user_id)
        user[:user_info] unless user[:error]
      end

      def handle_success hash_data
        hash_data[:error] = false
        hash_data
      end

      def handle_error e
        @logger.debug("slack_service error #{e.message}")
        NewRelic::Agent.notice_error(e)
        {:error => true, :error_message => e.message}
      end

  end
end
