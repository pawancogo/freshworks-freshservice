# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Collaboration
      class CreateCollaboration
        include ServiceBot::Collaboration::CreateCollaboration
        include ServiceBot::Collaboration::TemplateParamsFactory

        def initialize(params)
          super(params)
          @realm_channel_name = params[:realm_channel_name]
          @realm_channel_id = params[:realm_channel_id]
          @group_id = params[:group_id]
          @realm_team_name = params[:realm_team_name]
          @realm_team_id = params[:realm_team_id]
          @group_parent_id = params[:group_parent_id]
          @adaptive_card_template = :ticket_collaboration
        end

        private

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: context,
            template: @adaptive_card_template,
            template_params: template_params(context_item, @tool)
          ).collaboration_payload_ms_teams
        end

        def context
          { channel_type: @tool, ext_info: {
            realm: @tool,
            realm_channel_name: @realm_channel_name,
            group_id: @group_id,
            realm_channel_id: @realm_channel_id,
            realm_team_name: @realm_team_name,
            realm_team_id: @realm_team_id,
            group_parent_id: @group_parent_id
            }
          }
        end
      end
    end
  end
end
