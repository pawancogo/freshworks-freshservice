# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      class AssociateGroupChannel
        include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
        def initialize(params:)
          @params = params
        end

        def call
          add_group_channel_mapping
          send_notification
        end

        private

        def add_group_channel_mapping
          group_channel_mapping.execute if group_channel_mapping.valid?
        end

        def group_channel_mapping
          @_group_channel_mapping ||= ServiceBot::ExperienceHandler::Msteams::SaveGroupChannelMapping.new(params: @params)
        end

        def send_notification
          ServiceBot::Actions::PostMessage.new(payload: payload).call
          default_response
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: group_context,
            template: :simple_message_msteams,
            template_params: { message: message, weight: 'Default' }
          ).teams_channel_payload
        end

        def message
          group_channel_mapping.errors.present? ? group_channel_mapping.errors.messages[:base].first : I18n.t('answer_bot.templates.group_association_success')
        end

        def group_context
          { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id }
        end

        def default_response
          {}
        end
      end
    end
  end
end
