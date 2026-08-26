# frozen_string_literal: true

module Ticket
  class DetectedLanguageService
    Result = Struct.new(:ok, :error_key, :http_status, :data, :record, :exception, :error_options, keyword_init: true)

    def initialize(ticket:, params:, cname:)
      @ticket = ticket
      @params = params
      @cname = cname.to_s
    end

    def call
      curr_lang = resolved_from_language
      invalid = language_validation_failure(curr_lang)
      return invalid if invalid

      persist_and_sync!(@ticket.schema_less_ticket, curr_lang: curr_lang, prev_lang: previous_lang)
    rescue StandardError => e
      failure_from_exception(e)
    end

    private

    def language_validation_failure(curr_lang)
      return failure(:invalid_language, 400) if curr_lang.blank?
      return failure(:invalid_language, 400) unless TranslationUx::ApiValidations.locale_allowed?(curr_lang)

      nil
    end

    def failure_from_exception(exception)
      Rails.logger.error("[DetectedLanguageService] #{exception.class}: #{exception.message}")
      if exception.is_a?(ActiveRecord::RecordInvalid)
        failure(record: exception.record)
      else
        failure(exception: exception)
      end
    end

    def persist_and_sync!(schema_less, curr_lang:, prev_lang:)
      old_tc04 = TranslationUx::CentralSync.dup_text_tc04(schema_less)
      assign_detected_languages_change!(schema_less, curr_lang: curr_lang, prev_lang: prev_lang)
      schema_less.save!
      TranslationUx::CentralSync.push!(
        ticket: @ticket,
        old_text_tc04: old_tc04,
        new_text_tc04: TranslationUx::CentralSync.dup_text_tc04(schema_less)
      )

      emit_detected_language_change_metrics(prev_lang: prev_lang, curr_lang: curr_lang)

      Result.new(
        ok: true,
        data: {
          previous_lang: prev_lang,
          current_lang: curr_lang,
          changed_by: User.current.id,
          changed_at: (schema_less.detected_languages_change || {}).deep_symbolize_keys.dig(:ticket, :changed_at)
        }
      )
    end

    def emit_detected_language_change_metrics(prev_lang:, curr_lang:)
      return if prev_lang.to_s == curr_lang.to_s

      Copilot::TranslatorMetricsHandler.new(
        params: {
          module_name: 'Ticket',
          module_id: @ticket.display_id,
          event_type: 'put',
          metric_type: Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:DETECTED_LANGUAGES_CHANGE],
          detected_language: prev_lang,
          changed_language: curr_lang
        }
      ).call
    rescue StandardError => e
      Rails.logger.error("[DetectedLanguageService] copilot metrics: #{e.class}: #{e.message}")
    end

    def resolved_from_language
      @params[:from_language].presence ||
        @params.dig(@cname, :from_language).presence ||
        @params.dig(@cname, 'from_language').presence
    end

    def previous_lang
      langs = @ticket.schema_less_ticket.detected_languages
      from_detected = langs && (langs['ticket'] || langs[:ticket])

      @ticket.ticket_lang_change.presence || from_detected.presence || @ticket.ticket_lang
    end

    def assign_detected_languages_change!(schema_less, curr_lang:, prev_lang:)
      existing = (schema_less.detected_languages_change || {}).deep_symbolize_keys
      schema_less.detected_languages_change = existing.merge(
        ticket: {
          changed_by: User.current.id,
          changed_at: Time.current.iso8601,
          previous_lang: prev_lang,
          current_lang: curr_lang
        }
      )
    end

    def failure(error_key = nil, http_status = nil, error_options = {}, record: nil, exception: nil)
      attrs = record ? { record: record } : exception ? { exception: exception } : { error_key: error_key, http_status: http_status, error_options: error_options }
      Result.new(ok: false, **attrs)
    end
  end
end
