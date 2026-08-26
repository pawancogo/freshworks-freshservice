# frozen_string_literal: true

module UserFeedback
  class TranslationFeedbackBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :id, :selected_feedback, :additional_feedback, :account_id, :user_id, :note_id, :trace_id
      field :sentiment do |obj|
        Feedback.sentiments[obj.sentiment.to_sym]
      end
      field :event_timestamp do |_obj|
        Time.now.utc.iso8601(3)
      end
      field :ticket_id do |obj|
        obj.parent_context_id
      end
      field :module_name do |_obj|
        'Ticket'
      end
    end
  end
end
