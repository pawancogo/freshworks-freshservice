# frozen_string_literal: true
module ServiceBot
  module Msteams
    class FeatureConfigs
      MSTEAMS_FEATURES = %w[virtual_agent collaborate oncall_scheduling]

      def initialize(params: {})
        @account = Account.current
        @tenant_id = params[:tenant_id]
      end

      def call
        MSTEAMS_FEATURES.map do |feature|
          {
            name: feature,
            configs: configs(feature)
          }
        end
      end

      private

      def configs(feature)
        case feature
        when "virtual_agent"
          msteams_config_data
        when "collaborate"
          msteams_collaborate_configs
        end
      end

      def msteams_collaborate_configs
        # we only set msteams tenant_id for first tenant workspace and show the feature in the first workspace alone.
        # for other workspaces, we don't show the feature. So, we need to check if the tenant_id is set and then set true for first workspace alone.
        WorkspaceStrategies::Helpers::ServiceBot.fetch(:collaborate_configs, Config.collaboration.config, @tenant_id)
      end

      def msteams_config_data
        app.configs[:inputs].slice(:agent_updated, :reply_added, :note_added,
                                   :status_or_priority_changed, :group_updated,
                                   :service_request, :agent_change_approval,
                                   :requester_ticket_reply_added, :requester_ticket_resolved,
                                   :requester_service_request_approval, :requester_change_approval,
                                   :ml_suggestions, :mandate_business_rules, :testing_mode, :testing_group,
        ).merge(testing_group_data).merge(additional_config).merge({ whitelisted_groups: whitelisted_groups_list })
      end

      def app
        VirtualAgent::App.new(name: :msteams, tenant_id: @tenant_id)
      end

      def whitelisted_groups_list
        ServiceBot::Actions::WhitelistedGroups.new({ channel_type: "ms_teams" }).groups
      end

      def additional_config
        {
          legacy_va_customer: @account.mee_va_legacy_cx?,
          opt_for_advance_va: @account.va_summarize_enabled?
        }
      end

      def testing_group_data
        return {} if testing_group_users.blank?
        { testing_group: testing_group_config.merge(users: user_details) }
      end

      def testing_group_config
        app.configs[:inputs][:testing_group]
      end

      def testing_group_users
        @testing_group_users ||= app.configs[:inputs].dig(:testing_group, :users)
      end

      def user_details
        @account.users.where(id: testing_group_users).map do |user|
          { id: user.id, name: user.name, email: user.email, is_agent: user.agent?, avatar_url: user.avatar_url }
        end
      end
    end
  end
end
