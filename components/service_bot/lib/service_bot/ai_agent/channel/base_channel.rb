# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Channel
      class BaseChannel
        LOG_TAG = '[AiAgentChannel]'.freeze

        def initialize(account, channel_mappings_cache, ai_agents_cache)
          @account = account
          @channel_mappings_cache = channel_mappings_cache
          @ai_agents_cache = ai_agents_cache
          @users_cache = {}
        end

        def build_channel
          installed = installed_flag
          {
            type: channel_type.downcase,
            multi_instance: multi_instance?,
            installed: installed,
            va_enabled: va_enabled_flag,
            instances: build_instances(mode: :summary, installed: installed)
          }
        end

        def build_instances_detail
          build_instances(mode: :detail, installed: installed_flag)
        end

        protected

        def channel_type
          raise NotImplementedError
        end

        def multi_instance?
          false
        end

        def installed?
          raise NotImplementedError
        end

        # Legacy virtual agent toggle from the channel installed-application config.
        def va_enabled?
          false
        end

        def instances
          raise NotImplementedError
        end

        def instance_id(_instance)
          raise NotImplementedError
        end

        def instance_name(_instance)
          raise NotImplementedError
        end

        def instance_display_name(_instance)
          raise NotImplementedError
        end

        private

        def installed_flag
          installed?
        rescue StandardError => e
          log_warn('Error checking installation', e)
          false
        end

        def va_enabled_flag
          return false unless installed_flag

          !!va_enabled?
        rescue StandardError => e
          log_warn('Error checking va_enabled', e)
          false
        end

        def build_instances(mode:, installed:)
          return [] unless installed

          prefetch_testing_users if mode == :detail
          instances.map { |instance| build_instance(instance, mode:) }
        rescue StandardError => e
          log_warn("Error building instances", e)
          []
        end

        def build_instance(instance, mode:)
          inst_id = instance_id(instance)
          mappings = channel_mappings(inst_id)
          {
            id: inst_id,
            name: instance_name(instance),
            display_name: instance_display_name(instance),
            deployments: build_deployments(mappings, mode:)
          }.merge(extra_instance_fields(instance))
        end

        def instance_display_name(instance)
          instance_name(instance)
        end

        def extra_instance_fields(*)
          {}
        end

        def build_deployments(mappings, mode:)
          return [default_deployment] if mappings.empty?

          sorted_mappings(mappings).map do |mapping|
            build_deployment(mapping, mode:)
          end
        end

        def build_deployment(mapping, mode:)
          base = {
            status: mapping.deployment_status,
            testing_mode: mapping.testing_mode,
            agent: agent_info(mapping)
          }

          if mode == :detail
            base[:id] = mapping.id
            base[:testing_group] = build_testing_group(mapping) if mapping.testing_mode
            ensure_whitelisting_for_active(mapping)
            base[:launched_channels] = mapping.launched_channels if mapping.launched_channels.present?
          end

          base.compact
        end

        # Self-heal: launched_channels (and testing_group.channels) live in
        # our DB while freshconnect keeps the actual whitelist in its own
        # store. Flows that purge freshconnect (agent deactivation, undeploy,
        # archive/restore) can leave an active mapping in a state where the
        # deploy screen lists channels that aren't actually whitelisted
        # upstream. Re-publishing here is idempotent (CreateWhitelistGroups
        # is a no-op for entries already whitelisted) and best-effort
        # (errors are swallowed inside the service), so the read path stays
        # truthful for active deployments without leaking failures back to
        # the caller. Inactive/draft mappings are left alone - their
        # whitelist is restored by the next #deploy via
        # ensure_channel_whitelisting!.
        def ensure_whitelisting_for_active(mapping)
          return unless mapping.respond_to?(:active?) && mapping.active?

          ServiceBot::AiAgent::Services::WhitelistEnsureService.new(mapping: mapping).call
        end

        def channel_mappings(inst_id)
          key = [channel_type.to_s, inst_id.to_s]
          @channel_mappings_cache[key] || []
        end

        def sorted_mappings(mappings)
          mappings.sort_by { |m| [m.active? ? 0 : 1, -(m.deployed_at&.to_i || 0)] }
        end

        def default_deployment
          { status: AiAgentChannelMapping::DEPLOYMENT_STATUSES[:not_configured], testing_mode: false }
        end

        def agent_info(mapping)
          ai_agent = @ai_agents_cache[mapping.ai_agent_id]
          return nil unless ai_agent

          { id: ai_agent.agent_id.to_s, name: ai_agent.name }
        end

        def build_testing_group(mapping)
          testing_group = mapping.testing_group
          testing_group = testing_group.with_indifferent_access if testing_group.is_a?(Hash)
          user_ids = testing_group&.dig(:users) || []
          channels = testing_group&.dig(:channels) || []

          users = user_ids.present? ? user_ids.filter_map { |id| @users_cache[id] } : []
          result = { users: build_user_profiles(users) }
          result[:channels] = channels if channels.present?
          result
        end

        def prefetch_testing_users
          all_user_ids = @channel_mappings_cache.values.flatten
                                                .select { |m| m.testing_mode && m.channel.to_s == channel_type.to_s }
                                                .flat_map { |m| extract_user_ids(m) }
                                                .uniq
          return if all_user_ids.empty?

          @users_cache = @account.all_users.where(id: all_user_ids).index_by(&:id)
        end

        def extract_user_ids(mapping)
          testing_group = mapping.testing_group
          testing_group = testing_group.with_indifferent_access if testing_group.is_a?(Hash)
          testing_group&.dig(:users) || []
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
        rescue StandardError => e
          Rails.logger.debug("#{LOG_TAG} Failed to build profile URL for user #{user.id}: #{e.message}")
          nil
        end

        def log_warn(context, error)
          Rails.logger.warn(
            "#{LOG_TAG} #{context} for #{channel_type}: #{error.message}\n#{error.backtrace&.first(5)&.join("\n")}"
          )
        end
      end
    end
  end
end
