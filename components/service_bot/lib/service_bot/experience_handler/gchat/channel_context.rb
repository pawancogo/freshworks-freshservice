# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module ChannelContext
        def channel_context
          {
            channel_type: 'gchat',
            channel_thread_id: preserved_context['parent_thread_id'],
            realm_workspace_id: @params.dig(:client, :channel_unique_id),
            group_id: preserved_context['group_id'],
            user_email: user_email
          }
        end

        def user_email
          @params['app_users'].first['profile']['profile_unique_id']
        end

        def preserved_context
          @_preserved_context ||= ServiceBot::ExperienceHandler::Gchat::CardClickPayload.parse(@params)
        end
      end
    end
  end
end
