# frozen_string_literal: true

module ServiceBot
  module Channel
    module AiAgent
      class MsteamsController < BaseController
        MS_TEAMS = 'ms_teams'

        def oauth_url
          url_generator = IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(
            request: request,
            params: authorize_params
          )
          respond_with_payload({ authorize_url: url_generator.call }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#oauth_url failed: #{e.message}")
          render_error('Failed to generate authorization URL', :unprocessable_entity)
        end

        def create_testing_channel
          testing_group = ServiceBot::Msteams::TestingChannelManager.new(testing_channel_params, {}).call
          a3_testing_config_service.clear_cache
          respond_with_payload({
            channel: {
              id: testing_group[:channel_id],
              channel_name: testing_group[:channel_name],
              team_name: testing_group[:team_name],
              external_group_parent_id: testing_group[:group_parent_id]
            }
          }, status: :created)
        rescue StandardError => e
          handle_testing_channel_error(e)
        end

        def teams
          teams = fetch_group_parents
          raise ServiceBot::AiAgent::Errors::CustomError.new('Upstream teams fetch returned no data', 'UPSTREAM_FAILURE', :unprocessable_entity) unless teams

          teams_list = teams.map do |team|
            team = team.with_indifferent_access if team.is_a?(Hash)
            {
              group_parent_id: team[:group_parent_id].presence || team[:realm_team_id].presence || team[:external_id].presence,
              team_id: team[:realm_team_id].presence || team[:external_id].presence,
              team_name: team[:realm_team_name]
            }
          end
          respond_with_payload({ teams: teams_list }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#teams failed: #{e.message}")
          render_error('Failed to fetch teams', :unprocessable_entity)
        end

        def whitelist_channels
          respond_with_payload({ groups: build_whitelist_channels }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#whitelist_channels failed: #{e.message}")
          render_error('Failed to fetch whitelist channels', :unprocessable_entity)
        end

        def update_whitelist
          handler = ServiceBot::Msteams::WhitelistChannelsHandler.new(
            params: {
              configs: {
                existing_whitelist_groups: Array(params[:existing_whitelist_groups]),
                new_whitelist_groups: Array(params[:new_whitelist_groups])
              },
              tenant_id: params[:instance_id]
            }
          )
          handler.call
          update_mapping_launched_channels(MS_TEAMS)
          respond_with_payload({ success: true }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#update_whitelist failed: #{e.message}")
          render_error('Failed to update whitelist', :unprocessable_entity)
        end

        def search_whitelist
          respond_with_payload({ groups: search_filtered_channels }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#search_whitelist failed: #{e.message}")
          render_error('Failed to search whitelist channels', :unprocessable_entity)
        end

        def whitelisted_groups
          respond_with_payload({ group_parents: ServiceBot::Msteams::WhitelistedGroupsByParent.new(workspace_id: params[:instance_id]).call }, status: :ok)
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#whitelisted_groups failed: #{e.message}")
          render_error('Failed to fetch whitelisted groups', :unprocessable_entity)
        end

        private

        def fetch_group_parents
          response = ServiceBot::Actions::GroupParents.new(tool: MS_TEAMS, act_as: 'user').call
          return items_from(response) if response.success?
          return nil unless realm_user_not_found?(response)

          Rails.logger.info('[AiAgentDeploy] Msteams#teams - user not in realm; falling back to act_as=bot')
          response = ServiceBot::Actions::GroupParents.new(tool: MS_TEAMS, act_as: 'bot').call
          response.success? ? items_from(response) : nil
        end

        def fetch_msteams_channels(team_id)
          response = ServiceBot::Actions::MsteamsGroups.new(
            tool: MS_TEAMS, act_as: 'user', group_parent_id: team_id
          ).call
          return items_from(response) if response.success?
          return [] unless realm_user_not_found?(response)

          Rails.logger.info('[AiAgentDeploy] Msteams#whitelist_channels - user not in realm; falling back to act_as=bot')
          response = ServiceBot::Actions::MsteamsGroups.new(
            tool: MS_TEAMS,
            act_as: 'bot',
            group_parent_id: team_id
          ).call
          response.success? ? items_from(response) : []
        end

        def items_from(response)
          (response.body || {}).with_indifferent_access.dig(:data, :items)
        end

        def realm_user_not_found?(response)
          return false if response.success?
          body = (response.body || {}).with_indifferent_access
          body[:error_type].to_s == 'YP_USER_REALM_NOT_FOUND'
        end

        def build_whitelist_channels
          return existing_whitelisted_channels if selected_team_id.blank?
          fetch_msteams_channels(selected_team_id).map do |channel|
            channel = channel.with_indifferent_access if channel.is_a?(Hash)
            {
              id: channel[:id],
              channel_id: channel[:realm_channel_id],
              channel_name: channel[:realm_channel_name],
              is_whitelisted: channel[:is_whitelisted] == true
            }
          end
        end

        def search_filtered_channels
          term = params[:name].to_s.downcase
          return existing_whitelisted_channels.filter_map { |ch| build_search_channel(ch, term) } if selected_team_id.blank?
          all_channels = fetch_msteams_channels(selected_team_id)
          all_channels.filter_map do |channel|
            build_search_channel(channel, term)
          end
        end

        def selected_team_id
          params[:group_parent_id].presence || params[:team_id].presence
        end

        def existing_whitelisted_channels
          response = fetch_whitelisted_groups_response
          return [] unless response.success?

          groups = (response.body || {}).with_indifferent_access.dig(:data, :items) || []
          groups.map do |group|
            {
              id: group[:id],
              channel_id: group[:realm_channel_id],
              channel_name: group[:realm_channel_name],
              is_whitelisted: group[:is_whitelisted] == true
            }
          end
        end

        def fetch_whitelisted_groups_response
          scoped = whitelisted_groups_action(workspace_id: params[:instance_id]).call
          scoped_items = (scoped.body || {}).with_indifferent_access.dig(:data, :items) || []
          return scoped unless scoped.success? && scoped_items.empty? && params[:instance_id].present?

          whitelisted_groups_action.call
        end

        def whitelisted_groups_action(workspace_id: nil)
          whitelisted_groups_action_params = { channel_type: MS_TEAMS }
          whitelisted_groups_action_params[:workspace_id] = workspace_id if workspace_id.present?
          ServiceBot::Actions::WhitelistedGroups.new(whitelisted_groups_action_params)
        end

        def build_search_channel(channel, term)
          channel = channel.with_indifferent_access if channel.is_a?(Hash)
          channel_name = channel[:realm_channel_name] || channel[:channel_name]
          return nil unless channel_name.to_s.downcase.include?(term)

          {
            channel_id: channel[:realm_channel_id] || channel[:channel_id],
            channel_name: channel_name,
            type: channel[:type]
          }
        end

        def authorize_params
          {
            features: 'chat_ai_agent',
            app_upgrade: true,
            redirect_url: params[:redirect_url],
            workspace_id: params[:workspace_id]
          }
        end

        def testing_channel_params
          {
            testing_group: {
              channel_name: params[:channel_name],
              realm_team_id: params[:team_id],
              group_parent_id: params[:group_parent_id].presence || params[:team_id].presence,
              team_name: params[:team_name],
              users: Array(params[:users])
            }
          }.with_indifferent_access
        end

        def a3_testing_config_service
          @a3_testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(
            channel_type: MS_TEAMS,
            channel_instance_id: params[:instance_id]
          )
        end

        def handle_testing_channel_error(error)
          if error.is_a?(ServiceBot::AiAgent::Errors::CustomError)
            render_custom_error(error)
          else
            Rails.logger.error("[AiAgentDeploy] Msteams#create_testing_channel failed: #{error.message}")
            render_error('Failed to create testing channel', :unprocessable_entity)
          end
        end
      end
    end
  end
end
