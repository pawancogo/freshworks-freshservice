# frozen_string_literal: true

module Central
  class RuleSetConstant
    PAYLOAD_VERSION = {
      default: '1.0.0',
      account_create_update: '1.1',
      reply_generator_feedback: '1.1',
      resolution_notes_generator_feedback: '1.1',
      ticket_summary_generator_feedback: '1.1',
      writing_assistant_feedback: '1.1',
      freddy_copilot_usage_activity: '1.1.0',
      similar_ticket_suggestor_feedback: '1.0.0'
    }.with_indifferent_access.freeze
  end
end
