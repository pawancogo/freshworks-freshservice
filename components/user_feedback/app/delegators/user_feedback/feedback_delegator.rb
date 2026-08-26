# frozen_string_literal: true

module UserFeedback
  class FeedbackDelegator < BaseDelegator
    attr_accessor :parent_context_id, :context_id, :feature_type, :account_id, :current_user_id, :note_id

    validate :validate_parent_context_exists
    validate :validate_context_exists, if: -> { errors.blank? }
    validate :validate_duplicate_feedback, if: -> { errors.blank? && !translation? }
    validate :validate_feedback_from_other_user, if: -> { errors.blank? && similar_tkt_suggestion? }

    def initialize(params)
      @account_id = Account.current.id
      @current_user_id = User.current.id
      @parent_context_id = params[:parent_context_id]
      @context_id = params[:context_id]
      @feature_type = Feedback.feature_types.key(params[:feature_type].to_i)&.to_sym
      @note_id = params[:note_id]
    end

    private

    def validate_parent_context_exists
      errors.add(:parent_context_id, I18n.t('validation.invalid_ticket')) unless ticket_exists?(parent_context_id)
    end

    def validate_context_exists
      errors.add(:context_id, I18n.t('validation.feedback.invalid_context', context: context_name)) unless context_exists?
    end

    def validate_duplicate_feedback
      errors.add(:feedback, I18n.t('validation.duplicate_feedback')) if feedback_given_by_current_user?
    end

    def validate_feedback_from_other_user
      errors.add(:feedback, I18n.t('validation.duplicate_feedback')) if feedback_given_by_other_user?
    end

    def context_exists?
      send("#{context_name}_exists?", context_id)
    end

    def ticket_exists?(id)
      Account.current.tickets.where(display_id: id).exists?
    end

    def skill_exists?(id)
      SkillCore::Services::PublicInterface.skill_exists?(id)
    end

    def feedback_given_by_other_user?
      Feedback.feedback_by_others(account_id, parent_context_id, context_id, feature_type).exists?
    end

    def feedback_given_by_current_user?
      Feedback.validate_feedback(account_id, parent_context_id, context_id, current_user_id, feature_type).exists?
    end

    def similar_tkt_suggestion?
      feature_type.eql?(:similar_ticket_suggestion)
    end

    def translation?
      feature_type.eql?(:translation)
    end

    def context_name
      @context_name ||= case feature_type
      when :similar_ticket_suggestion
        :ticket
      when :skill_suggestion
        :skill
      when :translation
        :ticket
      end
    end
  end
end
