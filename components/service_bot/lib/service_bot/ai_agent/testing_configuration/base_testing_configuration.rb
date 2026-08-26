# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module TestingConfiguration
      class BaseTestingConfiguration
        include ServiceBot::AiAgent::TestingConfigHelper

        def initialize(mapping:, ai_agent:, params: {})
          @account = Account.current
          @mapping = mapping
          @ai_agent = ai_agent
          @params = (params || {}).with_indifferent_access
        end

        def call
          @first_time_activation = first_time_activation?
          # Snapshot user diff BEFORE update_users mutates the mapping, otherwise
          # new_users/notification_users compute against the post-merge state and
          # always come back empty for subsequent user additions.
          @users_snapshot = capture_user_snapshot

          update_start_date if @first_time_activation

          if testing_mode_disabled_in_params?
            disable_testing_mode
            return @mapping
          end

          update_testing_mode
          update_testing_group if testing_mode_enabled? || @first_time_activation
          schedule_activation_reminder if @first_time_activation
          @mapping
        end

        protected

        def channel_type
          raise NotImplementedError, 'Subclasses must implement channel_type'
        end

        def update_testing_group
          update_users
          return unless send_notification?

          add_users_to_channel
          send_notifications_to(channel_users_to_add)
        end

        def send_notification?
          channel_users_to_add.present? || @first_time_activation
        end

        # Mirrors TestingConfigHelper#send_notifications but uses the pre-mutation
        # user snapshot so that subsequent user additions get notified (today's
        # path queries the post-merge mapping and silently drops the diff).
        def send_notifications_to(users)
          return if users.empty?

          args = {
            users: users,
            platform: channel_type,
            ai_agent_name: @ai_agent&.name
          }.compact
          SidekiqWorker.enqueue(ServiceBot::VaTestingUserNotificationWorker, args)
        end

        # Template-method hook for inviting testing users into a platform
        # testing channel.
        #
        # Slack and MS Teams override this to call freshconnect and add the
        # users to the testing channel they own. SupportPortal has no
        # channel to invite into, so the default no-op is the correct
        # behaviour for it - this is intentional, not a stub. We deliberately
        # do NOT raise NotImplementedError (the way #channel_type does)
        # because that would force every future channel subclass to provide
        # a body, even ones that legitimately have nothing to do here.
        def add_users_to_channel
          # no-op by design
          nil
        end

        def testing_channel_id
          channels = Array(testing_group_data[:channels])
          channels.first&.dig(:id) || channels.first&.dig('id')
        end

        # Returns the user-set we should add to the testing channel and notify.
        # Computed from the snapshot taken before update_users mutated the mapping
        # so that subsequent user additions (current = [1], incoming = [1,2,3])
        # correctly classify [2,3] as the newly added users.
        def channel_users_to_add
          return [] unless @users_snapshot

          @first_time_activation ? @users_snapshot[:incoming] : @users_snapshot[:added]
        end

        def capture_user_snapshot
          incoming = Array(@params.dig(:testing_group, :users))
          existing = Array((@mapping.testing_group.presence || {})[:users] ||
                            (@mapping.testing_group.presence || {})['users'])
          { incoming: incoming, added: incoming - existing, existing: existing }
        end
      end
    end
  end
end
