# frozen_string_literal: true
module Erm
  module Migrate
    class MspSlackEnhancements
      def self.execute!(_args = {})
        begin
          create_slack_source
          workspace = Account.current.workspaces_from_cache_by_display_ids[Client::MSP_CLIENT_DISPLAY_ID]
          return unless workspace
          return if collaboration_config_exists?(workspace)

          create_collaboration_config(workspace)
          true
        rescue StandardError => e
          Rails.logger.error "MSP Slack migration failed for account #{Account.current.id} with #{e.message}"
          false
        end
      end

      def self.create_slack_source
        begin
          account = Account.current
          existing_slack = Account.current.ticket_sources_from_cache.find { |source| source.value == 'slack' }
          return existing_slack if existing_slack
          slack_source_data = TicketConstants::SOURCE_LIST_AFTER_EXCLUSION.select { |s| s[0].eql?(:slack) }
          Helpdesk::TicketSource.seed_many(:account_id, :value, :default, slack_source_data.map.with_index(1) do |src, pos|
            {
              account_id: account.id,
              value: src[1],
              choice_id: src[2],
              default: true,
              position: pos,
              field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source],
              visible: (src[3].blank? ? true : account.features_included?(src[3]))
            }
          end)
          Rails.logger.info "MSP Slack source created successfully :: Account:#{account.id}"
        rescue => e
          Rails.logger.error "Error: #{e.message}"
          return nil
        end
      end

      private

      def self.collaboration_config_exists?(workspace)
        ::Config.exists?(
          config_type: ::Config::TYPES[:collaboration],
          workspace_id: workspace.display_id,
          account_id: workspace.account_id
        )
      end

      def self.create_collaboration_config(workspace)
        ::Config.create!(
          config_type: ::Config::TYPES[:collaboration],
          config: default_collaboration_settings,
          workspace_id: workspace.display_id,
          account_id: workspace.account_id
        )
      end

      def self.default_collaboration_settings
        {
          ms_teams: { enabled: true, allow_channel_creation: true },
          slack: { enabled: true }
        }
      end
    end
  end
end
