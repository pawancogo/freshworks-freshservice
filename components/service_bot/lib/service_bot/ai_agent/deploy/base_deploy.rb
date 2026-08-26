# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Deploy
      # Persists channel mappings for an AI agent. Resolves the agent in #initialize
      # (raises ActiveRecord::RecordNotFound if +agent_id+ is unknown).
      class BaseDeploy
        LOG_TAG = '[AiAgentDeploy]'

        CHANNEL_SLACK = 'SLACK'
        CHANNEL_MS_TEAMS = 'MS_TEAMS'
        CHANNEL_SUPPORT_PORTAL = 'support_portal'

        def initialize(ai_agent_id:, instance_id:, params: {})
          @account = Account.current
          @ai_agent = @account.ai_agents.find_by!(agent_id: ai_agent_id)
          @instance_id = instance_id
          @params = (params || {}).with_indifferent_access
        end

        def save_draft
          run_deploy_flow(operation: 'save_draft', intro: 'setting status to :draft', mapping_finder: :find_or_initialize_mapping) do
            @mapping.status = :draft
          end
        end

        def deploy
          response = run_deploy_flow(operation: 'deploy', intro: 'setting status to :active', mapping_finder: :find_or_initialize_mapping) do
            @mapping.status = :active
            @mapping.deployed_at = Time.current
            @mapping.deployed_by = User.current&.id
          end
          ensure_channel_whitelisting!
          response
        end

        def update_deploy
          response = run_deploy_flow(operation: 'update_deploy', intro: 'setting status to :active', mapping_finder: :find_mapping!) do
            @mapping.status = :active
            @mapping.deployed_at ||= Time.current
            @mapping.deployed_by ||= User.current&.id
          end
          ensure_channel_whitelisting!
          response
        end

        def undeploy
          response = run_deploy_flow(operation: 'undeploy', intro: 'setting status to :draft', mapping_finder: :find_mapping!) do
            @mapping.status = :draft
          end
          clear_channel_whitelisting!
          response
        end

        protected

        def channel_type
          raise NotImplementedError, 'Subclasses must implement channel_type'
        end

        def instance_name
          raise NotImplementedError, 'Subclasses must implement instance_name'
        end

        private

        def run_deploy_flow(operation:, intro:, mapping_finder:)
          reset_testing_config_memo!
          Rails.logger.info("#{LOG_TAG} BaseDeploy##{operation} - #{intro}")
          @mapping = send(mapping_finder)
          initialize_mapping_defaults
          yield
          ApplicationRecord.transaction do
            apply_testing_config
            @mapping.save!
          end
          invalidate_testing_cache
          log_mapping_persisted(operation)
          build_response
        end

        def invalidate_testing_cache
          Rails.logger.info("#{LOG_TAG} BaseDeploy#invalidate_testing_cache - account_id=#{@account.id}, channel_type=#{channel_type}, instance_id=#{@instance_id}")
          ::AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(@account.id, channel_type, @instance_id)
          testing_config_service.cancel_activation_reminder unless @mapping.testing_mode
        end

        # Hook used by #undeploy and the AiAgent deactivation flow. Removes any
        # freshconnect whitelisting tied to this channel instance so a future
        # agent deploying to the same workspace/tenant doesn't inherit stale
        # whitelisted channels. No-op for channels that don't whitelist (e.g.
        # support_portal).
        def clear_channel_whitelisting!
          ServiceBot::AiAgent::Services::WhitelistCleanupService.new(
            channel_type: channel_type,
            channel_instance_id: @instance_id
          ).call
        end

        # Hook used by #deploy / #update_deploy. Re-publishes the persisted
        # channel selections (launched_channels + testing_group.channels) to
        # freshconnect so a fresh deploy of an archived/deactivated agent
        # restores its whitelist scope. Idempotent: existing whitelist entries
        # are no-ops on the freshconnect side.
        def ensure_channel_whitelisting!
          ServiceBot::AiAgent::Services::WhitelistEnsureService.new(mapping: @mapping).call
        end

        def testing_config_service
          @testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(
            channel_type: channel_type,
            channel_instance_id: @instance_id,
            ai_agent_id: @ai_agent&.id
          )
        end

        def reset_testing_config_memo!
          @testing_config = nil
        end

        def log_mapping_persisted(operation)
          Rails.logger.info(
            "#{LOG_TAG} BaseDeploy##{operation} - saved mapping id=#{@mapping.id}, status=#{@mapping.status}, " \
            "deployment_status=#{@mapping.deployment_status}"
          )
        end

        def find_or_initialize_mapping
          @account.ai_agent_channel_mappings.find_or_initialize_by(
            ai_agent_id: @ai_agent.id,
            channel: channel_type,
            channel_instance_id: @instance_id
          )
        end

        def find_mapping!
          @account.ai_agent_channel_mappings.find_by!(
            ai_agent_id: @ai_agent.id,
            channel: channel_type,
            channel_instance_id: @instance_id
          )
        end

        def initialize_mapping_defaults
          @mapping.account_id = @account.id if @mapping.new_record?
        end

        def apply_testing_config
          testing_config.call
        end

        def testing_config
          @testing_config ||= ServiceBot::AiAgent::TestingConfig.new(
            mapping: @mapping,
            ai_agent: @ai_agent,
            params: @params
          )
        end

        def build_response
          result = {
            channel_mapping: {
              id: @mapping.id,
              ai_agent_id: @ai_agent.agent_id,
              channel: @mapping.channel,
              name: instance_name,
              channel_instance_id: @mapping.channel_instance_id,
              agent_status: @mapping.status,
              testing_mode: @mapping.testing_mode,
              deployment: build_deployment
            }
          }
          log_response_summary
          result
        end

        def log_response_summary
          Rails.logger.info(
            "#{LOG_TAG} Deploy response: mapping_id=#{@mapping.id} channel=#{@mapping.channel} " \
            "agent_status=#{@mapping.status} deployment_status=#{@mapping.deployment_status} " \
            "ai_agent_id=#{@ai_agent.agent_id}"
          )
        end

        def build_deployment
          result = {
            status: @mapping.deployment_status,
            agent: { id: @ai_agent.agent_id.to_s, name: @ai_agent.name }
          }
          result[:testing_group] = build_testing_group if include_testing_group?
          result
        end

        def include_testing_group?
          @mapping.testing_mode && @mapping.testing_group.present?
        end

        def build_testing_group
          testing_group_data = (@mapping.testing_group || {}).with_indifferent_access
          user_ids = testing_group_data[:users] || []
          channels = testing_group_data[:channels] || []

          users = user_ids.present? ? fetch_users(user_ids) : []
          result = { users: build_user_profiles(users) }
          result[:channels] = channels if channels.present?
          result
        end

        def fetch_users(user_ids)
          @account.all_users.where(id: user_ids)
        end

        def build_user_profiles(users)
          users.map do |user|
            {
              id: user.id,
              name: user.name,
              email: user.email,
              profile_url: build_profile_url(user)
            }
          end
        end

        def build_profile_url(user)
          user.avatar_url_with_expiry(:thumb)
        rescue StandardError
          nil
        end
      end
    end
  end
end
