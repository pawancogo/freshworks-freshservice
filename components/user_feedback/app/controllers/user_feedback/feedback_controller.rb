# frozen_string_literal: true

module UserFeedback
  class FeedbackController < ApiApplicationController
    skip_before_action :load_object
    before_action :delegator_validation, only: [:create]
    before_action :check_translation_feedback_flag, only: [:create]

    # GET /_/feedback
    def show
      render_data(FeedbackBlueprint.render_as_hash(feedback, { view: :feedback_details, root: nil}))
    end

    # POST /_/feedback
    def create
      if @item.save!
        render_response(success: true, message: I18n.t('validation.success_feedback_message'))
      else
        render_response(success: false, message: I18n.t('validation.unsuccessful_feedback'))
      end
    end

    private

    def filter_params
      { account_id: current_account.id, parent_context_id: params['parent_context_id'], context_id: params['context_id'], feature_type: params['feature_type']}
    end

    def validate_params
      validator = CreateFeedbackValidation.new(params)
      render_custom_errors(validator, true) and return unless validator.valid?(action)
    end

    def delegator_validation
      render_custom_errors(delegator, true) and return unless delegator.valid?
    end

    def sanitize_params
      params[permit_cname] = params[cname].permit(*permit_keys)
      params[cname].merge!({ account_id: current_account.id, user_id: current_user.id })
      merge_metadata
    end

    private

    def merge_metadata
      return unless params[cname].key?(:metadata)

      params[cname].merge!(params[cname].delete(:metadata))
    end

    def validate_url_params
      validator = ShowFeedbackValidation.new(params)
      render_custom_errors(validator, true) and return unless validator.valid?(action)
    end

    def feedback
      feedback = ::UserFeedback::Feedback.get_feedback_data(filter_params)
      return feedback unless params.include?(:user_id)

      feedback.by_user(params[:user_id])
    end

    def delegator
      @delegator ||= FeedbackDelegator.new(params[cname])
    end

    def build_object
      @item = FeedbackFactory.build(params[cname])
    end

    def permit_keys
      feature_name = Feedback.feature_types.key(params[:feature_type].to_i).upcase
      "UserFeedback::FeedbackConstants::#{feature_name}_#{action.to_s.upcase}_FIELDS".constantize
    end

    def render_response(success:, message:)
      if success
        render_data({ feedback_id: @item.id, message: message }, status: :created)
      else
        render_data({ status: 'failure', message: message }, status: :bad_request)
      end
    end

    def check_translation_feedback_flag
      return unless @item.translation?
      return if current_account.ai_copilot_translation_ux_improvements?

      return render_request_error(:require_feature, 403, feature: 'ai_copilot_translation_ux_improvements')
    end
  end
end
