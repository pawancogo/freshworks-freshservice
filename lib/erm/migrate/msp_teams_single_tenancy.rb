# frozen_string_literal: true
module Erm
  module Migrate
    class MspTeamsSingleTenancy
      def self.execute!(_args = {})
        begin
          create_ms_teams_source
          true
        rescue StandardError => e
          Rails.logger.error "MSP Teams migration failed for account #{Account.current.id} with #{e.message}"
          false
        end
      end

      def self.create_ms_teams_source
        begin
          account = Account.current
          existing_teams = account.ticket_sources_from_cache.find { |source| source.value == 'ms_teams' }
          return existing_teams if existing_teams
          source_data = TicketConstants::SOURCE_LIST_AFTER_EXCLUSION.select { |s| s[0].eql?(:ms_teams) }
          Helpdesk::TicketSource.seed_many(:account_id, :value, :default, source_data.map.with_index(1) do |src, pos|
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
          Rails.logger.info "MSP Teams source created successfully :: Account:#{account.id}"
        rescue => e
          Rails.logger.error "Error: #{e.message}"
          return nil
        end
      end
    end
  end
end
