# frozen_string_literal: true
module ServiceBot
  module Gchat
    class FeatureConfigs
      GCHAT_FEATURES = %w[virtual_agent].freeze

      def initialize(params: {})
        @account = Account.current
      end

      def call
        GCHAT_FEATURES.map do |feature|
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
          virtual_agent_configs
        end
      end

      def virtual_agent_configs
        current_space.configs.deep_merge(**advance_va_configs, **testing_group_data)
      end

      def current_space
        @_current_space ||= @account.gchat_app
      end

      def advance_va_configs
        {
          legacy_va_customer: @account.mee_va_legacy_cx?,
          opt_for_advance_va: @account.va_summarize_enabled?
        }
      end

      def testing_group_data
        return {} if testing_group_users.blank?
        { testing_group: current_space.configs[:testing_group].merge(users: user_details) }
      end

      def testing_group_users
        @testing_group_users ||= current_space.configs.dig(:testing_group, :users)
      end

      def user_details
        @account.users.where(id: testing_group_users).map do |user|
          { id: user.id, name: user.name, email: user.email, is_agent: user.agent?, avatar_url: user.avatar_url }
        end
      end
    end
  end
end
