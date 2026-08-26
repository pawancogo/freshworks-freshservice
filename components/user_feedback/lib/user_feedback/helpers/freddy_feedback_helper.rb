# frozen_string_literal: true

module UserFeedback
  module Helpers
    module FreddyFeedbackHelper
      FEEDBACK_OPTIONS = %w[
        too_long too_short poorly_formatted not_relevant not_factually_correct lacks_empathy
        outdated factually_incorrect wrong_source difficult_to_understand others reason_not_listed
      ].freeze
      REQUIRED_KEYS = %w[prompt_io_trace_id sentiment feedback_type].freeze
      VALID_SENTIMENTS = %w[positive negative].freeze
      VALID_FEEDBACK_TYPES = %w[reply_generator_feedback writing_assistant_feedback ticket_summary_generator_feedback resolution_notes_generator_feedback similar_ticket_summary_feedback].freeze

      def valid?
        params_valid? && sentiment_valid? && feedback_type_valid?
      end

      private

      def params_valid?
        missing_keys = REQUIRED_KEYS - params[:freddy_feedback].keys
        return true if missing_keys.empty?
        error_response('validation.missing_required_data')
      end

      def sentiment_valid?
        return error_response('validation.invalid_sentiment') unless VALID_SENTIMENTS.include?(params[:freddy_feedback][:sentiment])
        feedback_valid? if params[:freddy_feedback][:sentiment] == "negative"
        true
      end

      def feedback_valid?
        case
        when selected_feedback.blank?
          error_response('validation.missing_selected_feedback')
        when invalid_feedback_selection?
          error_response('validation.invalid_selected_feedback')
        when other_reason_selected? && params[:freddy_feedback][:additional_feedback].blank?
          error_response('validation.missing_additional_feedback')
        when !other_reason_selected? && params[:freddy_feedback][:additional_feedback].present?
          error_response('validation.missing_other_field')
        end
      end

      def selected_feedback
        @selected_feedback ||= params[:freddy_feedback][:selected_feedback]&.split(',')&.map(&:strip) || []
      end

      def invalid_feedback_selection?
        (selected_feedback - FEEDBACK_OPTIONS).present?
      end

      def other_reason_selected?
        (selected_feedback & %w[others reason_not_listed]).present?
      end

      def feedback_type_valid?
        return true if VALID_FEEDBACK_TYPES.include?(params[:freddy_feedback][:feedback_type])
        error_response('validation.invalid_feedback_type')
      end

      def error_response(key, status: :bad_request)
        render json: { status: 'failure', message: I18n.t(key) }, status: status
        false
      end
    end
  end
end
