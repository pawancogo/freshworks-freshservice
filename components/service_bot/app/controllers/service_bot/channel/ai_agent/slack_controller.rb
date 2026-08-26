# frozen_string_literal: true

module ServiceBot
  module Channel
    module AiAgent
      class SlackController < BaseController
        SLACK = 'slack'

        def authorize
          url_generator = IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(
            request: request,
            params: authorize_params
          )
          authorize_url = url_generator.call
          respond_with_payload({ authorize_url: authorize_url }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Slack#authorize failed: #{e.message}")
          render_error('Failed to generate authorization URL', :unprocessable_entity)
        end

        def create_testing_channel
          testing_group = ServiceBot::Slack::TestingChannelManager.new(
            testing_channel_params,
            {}, # testing_group is not used in this context
            params[:instance_id]
          ).call

          a3_testing_config_service.clear_cache

          respond_with_payload({
            channel: {
              id: testing_group[:channel_id],
              channel_name: testing_group[:channel_name]
            }
          }, status: :created)
        rescue StandardError => e
          handle_testing_channel_error(e)
        end

        def whitelist_channels
          all_channels = ServiceBot::Actions::SlackGroups.new(
            params: { workspace_id: params[:instance_id] }
          ).call || []
          whitelisted = ServiceBot::Actions::WhitelistedGroups.new(
            channel_type: SLACK, workspace_id: params[:instance_id]
          )
          whitelisted_ids = whitelisted.group_ids

          channels = all_channels.map do |channel|
            {
              id: channel['id'],
              channel_id: channel['realm_channel_id'],
              channel_name: channel['realm_channel_name'],
              type: channel['type'],
              is_archived: channel['is_archived'],
              is_whitelisted: whitelisted_ids.include?(channel['id'])
            }
          end

          respond_with_payload({ groups: channels }, status: :ok)
        end

        def update_whitelist
          service = ServiceBot::Slack::WhitelistGroupsService.new(
            params: {
              workspace_id: params[:instance_id],
              configs: { whitelisted_groups: params[:whitelisted_groups] },
              act_as: 'bot'
            }
          )
          success = service.call

          if success
            update_mapping_launched_channels(SLACK)
            respond_with_payload({ success: true }, status: :ok)
          else
            render_error('Failed to update whitelist', :unprocessable_entity)
          end
        end

        def search_whitelist
          all_channels = ServiceBot::Actions::SlackGroups.new(
            params: { workspace_id: params[:instance_id] }
          ).call || []

          term = params[:name].to_s.downcase
          filtered = all_channels.select { |channel| channel['realm_channel_name'].to_s.downcase.include?(term) }

          channels = filtered.map do |channel|
            {
              channel_id: channel['realm_channel_id'],
              channel_name: channel['realm_channel_name'],
              type: channel['type'],
              is_archived: channel['is_archived']
            }
          end

          respond_with_payload({ groups: channels }, status: :ok)
        end

        private

        def authorize_params
          {
            features: 'chat_ai_agent',
            app_upgrade: true,
            workspace_id: params[:workspace_id],
            redirect_url: params[:redirect_url]
          }
        end

        def testing_channel_params
          {
            testing_group: {
              channel_name: params[:channel_name],
              users: Array(params[:users])
            }
          }.with_indifferent_access
        end

        def a3_testing_config_service
          @a3_testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(
            channel_type: SLACK,
            channel_instance_id: params[:instance_id]
          )
        end

        def handle_testing_channel_error(error)
          if error.is_a?(ServiceBot::AiAgent::Errors::CustomError)
            render_custom_error(error)
          else
            Rails.logger.error("[AiAgentDeploy] Slack#create_testing_channel failed: #{error.message}")
            render_error('Failed to create testing channel', :unprocessable_entity)
          end
        end
      end
    end
  end
end
