# frozen_string_literal: true

class LanguagesController < ApiApplicationController
  skip_before_action :load_object, :load_objects, :validate_filter_params, raise: false
  before_action :check_copilot, only: [:translate, :detect]
  def index
    @response_data = { languages: languages_json }
    render '/response', status: :ok
  end

  def detect
    Language::DetectAsync.new(params: detect_params).call
    render_data({}, status: :accepted)
  end

  def translate
    Language::TranslateAsync.new(params: translate_params).call
    render_data({}, status: :accepted)
  end

private

  def check_copilot
    return if account.freddy_translations_enabled?
    render_request_error(:require_feature, 403, feature: :freddy_copilot )
  end

  def detect_params
    {
      context: params[:context].slice(:channel_name, :context_type, :ti),
      messages: params[:messages].map do |message|
        message.slice(:ref).merge(text: remove_space_symbols(message[:text]))
      end
    }
  end

  def remove_space_symbols(text)
    text && text.gsub('&nbsp;', ' ').squish
  end

  def translate_params
    {
      context: params[:context].slice(:channel_name, :context_type, :ti),
      messages: params[:messages].map { |message| message.slice(:ref, :to, :texts) }
    }
  end

  def languages_json
    AccountBlueprint.render_as_hash(languages, view: :languages)
  end

  def languages
    [primary_language].tap do |output|
      output.push(*supported_languages) if supported
    end
  end

  def primary_language
    { code: current_portal.language, primary: true }
  end

  def supported_languages
    Account.current.supported_languages.each_with_object([]) do  |code, output|
      output.push({code: code})
    end
  end

  def supported
    @_supported ||= params[:supported]&.to_bool
  end

  def current_portal
    @_current_portal ||= begin
      params[:portal_id] ? current_account.portals.find(params[:portal_id]) : current_account.main_portal
    end
  end
end
