# frozen_string_literal: true

class GenAiController < ApiApplicationController
  skip_before_action :load_object
  before_action :requires_feature, :validate_writing_assistant_params, only: %i[expand_text rephrase_text tone_enhancer]
  ARTICLE_START_PLACEHOLDER = '___ARTICLE_START___'.freeze

  # GET /api/_/gen-ai/rts-message?id=1234
  def rts_message
    message = BaseRedis.get_key("RTS_MESSAGE_#{params[:id]}")
    return render_data({ message: nil }) if message.blank?
    data = JSON.parse(message)
    data['generated_text'] = sanitize_generated_text(data['generated_text']) if data['generated_text'].present?
    render_data({ message: data.to_json })
  end

  # POST /api/_/gen-ai/expand-text
  def expand_text
    response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: writing_assistant_params, path: :expand_text_path).call
    render_data(response[:data], status: response[:status])
  end

  # POST /api/_/gen-ai/rephrase-text
  def rephrase_text
    response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: writing_assistant_params, path: :rephrase_text_path).call
    render_data(response[:data], status: response[:status])
  end

  # POST /api/_/gen-ai/tone-enhancer
  def tone_enhancer
    response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: writing_assistant_params, path: :tone_enhancer_path).call
    render_data(response[:data], status: response[:status])
  end

  private

  def sanitize_generated_text(text)
    updated_text = set_article_markers(text)
    sanitized_text = Helpdesk::HtmlSanitizer.sanitize_article(updated_text)
    restore_article_markers(sanitized_text)
  end

  def set_article_markers(text)
    text.gsub('<article start>', ARTICLE_START_PLACEHOLDER)
      .gsub('<article_start>', ARTICLE_START_PLACEHOLDER)
  end

  def restore_article_markers(text)
    text.gsub(ARTICLE_START_PLACEHOLDER, '<article_start>')
  end

  def writing_assistant_params
    @writing_assistant_params ||= if current_action?('tone_enhancer')
      params.require(:gen_ai).permit(:text, :tone, :target_lang, context: {})
    else
      params.require(:gen_ai).permit(:text, :target_lang, context: {})
    end
  end

  def validate_writing_assistant_params
    writing_assistant_validation = GenerativeAi::WritingAssistantValidation.new(writing_assistant_params, nil, true)
    render_errors(writing_assistant_validation.errors, writing_assistant_validation.error_options) unless writing_assistant_validation.valid?(action)
  end

  def requires_feature
    render_request_error(:require_feature, 403) unless current_account.writing_assistant_enabled? || current_account.freddy_copilot_exception?
  end

  # TODO: Remove this once freddy_copilot_exception is removed for all accounts
  # We are allowing access to writing assistant APIs without `ai_writing_assistant` privilege for accounts that have `freddy_copilot_exception` enabled
  # Accounts with `freddy_copilot_exception` enabled will have not have `ai_writing_assistant` privilege
  # Accounts without `freddy_copilot_exception`Agents with privilege `ai_writing_assistant` will have access to writing assistant APIs, since it is part of "Freddy AI" role
  def allowed_to_access?
    super || current_account.freddy_copilot_exception?
  end
end
