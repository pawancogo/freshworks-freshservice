# frozen_string_literal: true
module UserFeedback
  class FeedbackConstants
    TICKET_SKILL_FEEDBACK = 'ticket_skill_feedback'
    SIMILAR_TICKET_SUGGESTION_FEEDBACK = 'similar_ticket_suggestor_feedback'
    TRANSLATION_FEEDBACK = 'translation_feedback'

    SIMILAR_TICKET_SUGGESTION_CREATE_FIELDS = [
      :sentiment,
      :feature_type,
      { metadata: [:context_id, :parent_context_id] }
    ].freeze

    TRANSLATION_CREATE_FIELDS = [
      :sentiment,
      :feature_type,
      { metadata: [:context_id, :parent_context_id, :parent_context_type, :selected_feedback, :additional_feedback, :note_id] }
    ].freeze

    SIMILAR_TICKET_SUGGESTION_SHOW_FIELDS = %i[context_id parent_context_id feature_type].freeze

    SKILL_SUGGESTION_CREATE_FIELDS = [
      :sentiment,
      :feature_type,
      { metadata: [:context_id, :parent_context_id, :parent_context_type, :selected_feedback, :additional_feedback] }
    ].freeze

    SKILL_SUGGESTION_SHOW_FIELDS = %i[context_id parent_context_id feature_type user_id].freeze

    MODULE_NAMES = {
      similar_ticket_suggestion: 'Ticket'
    }.freeze
  end
end
