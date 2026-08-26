# frozen_string_literal: true
module UserFeedback
  class Feedback < ApplicationRecord
    self.table_name = :feedbacks
    self.primary_key = :id

    include ::UtilityConcerns::CentralService

    belongs_to_account

    FEATURE_TYPES = {
      similar_ticket_suggestion: 0,
      skill_suggestion: 1,
      translation: 2
    }.freeze

    SENTIMENTS = { negative: 0, positive: 1 }.freeze

    enum feature_type: FEATURE_TYPES

    enum sentiment: SENTIMENTS

    attr_accessor :selected_feedback, :additional_feedback, :feedback_type, :note_id, :trace_id

    central_publishable blueprint: ::UserFeedback::FeedbackBlueprint, on: :create

    scope :validate_feedback, ->(account_id, parent_context_id, context_id, user_id, feature_type) {
      where(
        parent_context_id: parent_context_id,
        context_id: context_id,
        user_id: user_id,
        account_id: account_id,
        feature_type: feature_type
      )
    }

    scope :feedback_by_others, ->(account_id, parent_context_id, context_id, feature_type) {
      where(
        parent_context_id: parent_context_id,
        context_id: context_id,
        account_id: account_id,
        feature_type: feature_type
      )
    }

    scope :get_feedback_data, ->(options = {}) {
      where(
        parent_context_id: options[:parent_context_id],
        account_id: options[:account_id],
        feature_type: options[:feature_type]
      ).where(['context_id IN(?)', options[:context_id].split(',')])
    }

    scope :by_user, ->(user_id) { where(user_id: user_id) }

    private

    def payload_type(_operation)
      "UserFeedback::FeedbackConstants::#{feature_type.upcase}_FEEDBACK".constantize
    end
  end
end
