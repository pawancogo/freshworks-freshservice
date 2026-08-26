# frozen_string_literal: true

module Ticket
  class TicketUserPreferencesService
    Result = Struct.new(:ok, :error_key, :http_status, :data, :record, :exception, :error_options, keyword_init: true)

    def initialize(ticket:, params:, cname:)
      @ticket = ticket
      @params = params
      @cname = cname
      @user_id = User.current.id
    end

    def call
      prefs = TranslationUx::ApiValidations.extract_reply_translation_preferences(@params, @cname)
      return failure(:invalid_field, 400) if prefs.empty?

      old_text_tc04 = TranslationUx::CentralSync.dup_text_tc04(@ticket.schema_less_ticket)
      apply_reply_translation_toggle!(
        @ticket.schema_less_ticket,
        user_id: @user_id,
        reply_translation_toggle_disabled: prefs[:reply_translation_toggle_disabled]
      )
      TranslationUx::CentralSync.push!(
        ticket: @ticket,
        old_text_tc04: old_text_tc04,
        new_text_tc04: TranslationUx::CentralSync.dup_text_tc04(@ticket.schema_less_ticket)
      )
      reply_translation_off = @ticket.schema_less_ticket.reply_translation_disabled_user_ids.include?(@user_id)
      emit_reply_translate_preference_metrics(reply_translation_off: reply_translation_off, prefs: prefs)
      Result.new(
        ok: true,
        data: { ticket_user_preferences: { reply_translation_toggle_disabled: reply_translation_off } }
      )
    rescue StandardError => e
      Rails.logger.error("[TicketUserPreferencesService] #{e.class}: #{e.message}")
      if e.is_a?(ActiveRecord::RecordInvalid)
        failure(record: e.record)
      else
        failure(exception: e)
      end
    end

    private

    def emit_reply_translate_preference_metrics(reply_translation_off:, prefs:)
      metric_keys = get_metric_keys(reply_translation_off: reply_translation_off, prefs: prefs)
      base_params = {
        module_name: 'Ticket',
        module_id: @ticket.display_id,
        event_type: 'put',
        reply_translation_disabled: reply_translation_off,
        preview_clicks: prefs[:preview_clicked].presence,
        reply_translate_failed: prefs[:has_translation_error].presence,
        reply_translate_turned_off_after_nudge: prefs[:same_language_nudge_shown].presence
      }.compact
      metric_keys.each do |key|
        base_params[:metric_type] = Freddy::CopilotConstants::TRANSLATOR_ACTIONS[key]
        emit_translator_metric(base_params)
      end
    end

    def get_metric_keys(prefs:, reply_translation_off:)
      result = [] << (reply_translation_off ? :REPLY_TRANSLATE_TURNED_OFF : :REPLY_TRANSLATE_TURNED_ON)
      metric_map = Freddy::CopilotConstants::TRANSLATOR_METRIC_MAP
      metric_map.each do |pref_key, metric_key|
        result << metric_key if prefs[pref_key]
      end
      result
    end

    def emit_translator_metric(params)
      Copilot::TranslatorMetricsHandler.new(params: params).call
    rescue StandardError => e
      Rails.logger.error("[TicketUserPreferencesService] copilot metrics: #{e.class}: #{e.message}")
    end

    def apply_reply_translation_toggle!(schema_less, user_id:, reply_translation_toggle_disabled:)
      schema_less.with_lock do
        user_ids = Array(schema_less.reply_translation_disabled_user_ids)
        new_ids = reply_translation_toggle_disabled ? (user_ids | [user_id]) : (user_ids - [user_id])
        schema_less.update!(reply_translation_disabled_user_ids: new_ids)
      end
    end

    def failure(error_key = nil, http_status = nil, error_options = {}, record: nil, exception: nil)
      return Result.new(ok: false, record: record) if record
      return Result.new(ok: false, exception: exception) if exception

      Result.new(ok: false, error_key: error_key, http_status: http_status, error_options: error_options)
    end
  end
end
