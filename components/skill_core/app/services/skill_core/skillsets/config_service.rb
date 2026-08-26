# frozen_string_literal: true

module SkillCore
  module Skillsets
    class ConfigService
      attr_reader :account

      def initialize(account: ::Account.current)
        @account = account
      end

      def seed_configs
        return unless account

        seed_account_level_config
        seed_workspace_level_configs
      end

      def delete_configs
        return unless account

        destroy_skillset_configs
      end

      private

      def seed_account_level_config
        ::Config.skillset = ::SkillCore::Skillsets::Constants::GLOBAL_SKILLSET_CONFIG
      end

      def seed_workspace_level_configs
        actual_workspace = ::Workspace.current
        non_global_workspaces.find_each do |workspace|
          begin
            workspace.make_current
            seed_workspace_config(workspace)
          rescue => e
            log_error("Error while seeding skillset config for workspace #{workspace.id}", e)
          end
        end
      ensure
        ::Workspace.reset_current
        actual_workspace&.make_current
      end

      def destroy_skillset_configs
        actual_workspace = ::Workspace.current
        skillset_configs.find_each do |config|
          begin
            config.workspace&.make_current
            config.destroy!
          rescue => e
            log_error("Error while deleting skillset config for workspace #{config.workspace_id}", e)
          end
        end
      ensure
        ::Workspace.reset_current
        actual_workspace&.make_current
      end

      def seed_workspace_config(workspace)
        ::Config.ws_skillset = { workspace: workspace }.merge!(::SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
      end

      def non_global_workspaces
        account.workspaces_from_cache.visible
      end

      def skillset_configs
        account.configs.where(config_type: skillset_config_types).includes(:workspace)
      end

      def skillset_config_types
        [::Config::TYPES[:skillset], ::Config::TYPES[:ws_skillset]]
      end

      def log_error(context, error)
        TaggedLogWriter.error(
          msg: "#{context} for account #{account&.id}: Message: #{error.message} - Backtrace: #{error.backtrace.join("\n")}",
          tag: 'Skillset Feature Callbacks'
        )
      end
    end
  end
end
