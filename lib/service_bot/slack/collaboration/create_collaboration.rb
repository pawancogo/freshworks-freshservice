# frozen_string_literal: true

module ServiceBot
  module Slack
    module Collaboration
      class CreateCollaboration
        include ServiceBot::Collaboration::CreateCollaboration
        include ServiceBot::Collaboration::TemplateParamsFactory

        def initialize(params)
          super(params)
          @realm_channel_name = params[:realm_channel_name]
          @group_id = params[:group_id]
          @realm_channel_id = params[:realm_channel_id]
          @adaptive_card_template = params[:adaptive_card_template]
          @channel_type = params[:channel_type]
        end

        def call
          response = super
          add_users_to_channel.call if @channel_type.eql?('PUBLIC') && response.status.eql?(200)
          response
        end

        private

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: context,
            template: @adaptive_card_template,
            template_params: template_params(context_item, @tool)
          ).collaboration_payload_slack
        end

        def context
          { channel_type: @tool, ext_info: {
            realm: @tool,
            realm_channel_name: @realm_channel_name,
            group_id: @group_id
            }
          }
        end

        def add_users_to_channel
          params = {group_id: @group_id, agent_emails: [User.current.email], tool: @tool}
          @_add_users_to_channel ||= ServiceBot::Collaboration::AddUsersChannel.new(params)
        end
      end
    end
  end
end
