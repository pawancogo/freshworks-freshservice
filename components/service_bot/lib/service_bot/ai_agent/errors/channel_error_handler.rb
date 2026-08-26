# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Errors
      module ChannelErrorHandler
        RESOURCE_ALREADY_EXISTS = 'RESOURCE_ALREADY_EXISTS'
        CHANNEL_NAME_LINKED_TO_ARCHIVED = 'ChannelNameLinkedToArchived'

        def handle_channel_creation_errors(channel, platform:)
          error_message, error_code, error_status = handle_error_details(channel, platform)
          raise ServiceBot::AiAgent::Errors::CustomError.new(error_message, error_code, error_status) if error_message
        end

        def handle_bot_install_errors(_response)
          raise ServiceBot::AiAgent::Errors::CustomError.new(
            'Failed to add agent to the selected team', 'BOT_INSTALL_FAILED', :unprocessable_entity
          )
        end

        private

        def handle_error_details(channel, platform)
          case channel.status
          when 409
            handle_conflict(channel, platform)
          when 422
            handle_unprocessable_entity(platform)
          else
            handle_unknown_error(platform)
          end
        end

        def handle_conflict(channel, platform)
          error_type = extract_error_type(channel)

          case error_type
          when RESOURCE_ALREADY_EXISTS
            ['Channel name already taken', RESOURCE_ALREADY_EXISTS, :conflict]
          when CHANNEL_NAME_LINKED_TO_ARCHIVED
            ['Channel name is archived', RESOURCE_ALREADY_EXISTS, :conflict]
          else
            handle_unknown_error(platform)
          end
        end

        def handle_unprocessable_entity(platform)
          case platform.to_sym
          when :slack
            ['This action requires Slack workspace admin privileges', 'SLACK_ADMIN_REQUIRED', :unprocessable_entity]
          else
            handle_unknown_error(platform)
          end
        end

        def handle_unknown_error(platform)
          ["Unexpected #{platform} channel error", 'UPSTREAM_FAILURE', :internal_server_error]
        end

        def extract_error_type(channel)
          body = channel.body
          return nil unless body.is_a?(Hash)

          body['error_type'] || body['error']
        end
      end
    end
  end
end
