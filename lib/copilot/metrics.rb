# frozen_string_literal: true

module Copilot
  class Metrics
    ALLOWED_EXTRA_PARAMS = [
      :reply_id, :source, :sent_at, :intent, :reply_using_ai, :reply_open, :resolved_in,
      :detected_language, :changed_language, :reply_translation_disabled
    ].freeze
    EVENTS_MAP = {
      freshservice: {
        response_suggester: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        ticket_summary: -> (params) { ",body:#{Copilot::Metrics.ticket_summary_copilot_body(params)}" },
        ticket_resolution_notes: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        similar_incident_suggester: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        ticket_field_suggester: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        article_generator: -> (_params)  { ",body:" },
        writing_assistant: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        conversation_summary: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        translation: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        auto_translate: -> (params) { ",body:#{params.slice(:module_name, :module_id, :auto_translate_disabled)}" },
        freddy_pir: -> (params) { ",body:#{Copilot::Metrics.copilot_body(params)}" },
        user_privilege_access: ->(params) { ",body:#{params}" },
        kb_insights: ->(params) { ",body:#{params}" },
        single_click_copilot_license_assignment: ->(params) { ",body:#{params}" }
      }
    }.with_indifferent_access

    def initialize(type:, params:, source: :freshservice, event_type: nil, freddy_message_id: nil, submitted_response: nil)
      @type = type
      @params = params
      @source = source
      @event_type = event_type.presence || ""
      @freddy_message_id = freddy_message_id.presence || ""
      @submitted_response = submitted_response.presence || ""
    end

    def call
      FsLogger.copilot(logging_text) if tracked_action?
    rescue StandardError => e
      Rails.logger.info("Error while logging copilot metrics with uuid: #{Thread.current[:message_uuid]}, message: #{e.message}")
    end

    private

    def tracked_action?
      EVENTS_MAP.dig(@source, @type).present?
    end

    def logging_text
      common_params + EVENTS_MAP[@source][@type].call(@params) + ",evt:#{@event_type},fid:#{@freddy_message_id},sub_res:#{@submitted_response}"
    end

    def common_params
      "acc_id:#{Account.current.id},usr_id:#{user_id},act:#{@type.downcase},src:#{@source}"
    end

    def user_id
      @params[:user_id].presence || User.current&.id
    end

    def self.copilot_body(params)
      ticket_id = fetch_ticket_id(params)
      body = { created_at: Time.zone.now }
      body[:ticket_id] = ticket_id if ticket_id.present?
      body.merge!(params.dup.symbolize_keys.slice(*ALLOWED_EXTRA_PARAMS))
      body.to_json
    end

    def self.ticket_summary_copilot_body(params)
      ticket_id = fetch_ticket_id(params)
      return if ticket_id.blank?
      {
        ticket_id: ticket_id,
        summary: params[:summary],
        initiated_by: params[:initiated_by],
        regenerated: params[:regenerated]
      }.compact.to_json
    end

    def self.fetch_ticket_id(params)
      params.dig('context', 'ticket_id') || (params[:module_id] if params[:module_name] == 'Ticket')
    end
  end
end
