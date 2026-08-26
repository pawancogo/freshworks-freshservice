# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class KbaseInsightsOnboarder
      def initialize(freddy_config:)
        @freddy_config = freddy_config
      end
      def call
        return unless kbase_insights_toggle_state_changed?
        seed_kbase_insights_ticket_source
      end

      def seed_kbase_insights_ticket_source
        return if kbase_insights_ticket_source.present?
        create_ticket_source
      end

      private

      def create_ticket_source
        begin
          field = Account.current.ticket_sources.build(visible: true, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source], value: 'knowledge_cues')
          field.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]
          field.position = Helpdesk::TicketSource.default_sources.last.position + 1
          field.default = true
          field.save!
        rescue => e
          Rails.logger.error "Error while saving knowledge_cues source for acc_id - #{Account.current.id} - #{e.message}"
          NewRelic::Agent.notice_error(e, { error_desc: "Error while saving knowledge_cues source - #{Account.current.id}" })
        end
      end

      def kbase_insights_ticket_source
        Account.current.ticket_sources_from_cache.detect(&:knowledge_cue?)
      end

      def kbase_insights_toggle_state_changed?
        return false if @freddy_config.previous_changes['config'].blank?
        old_config, new_config = @freddy_config.previous_changes['config']
        old_config['kbase_insights'] != new_config['kbase_insights']
      end
    end
  end
end
