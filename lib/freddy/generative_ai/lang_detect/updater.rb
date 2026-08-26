# frozen_string_literal: true
module Freddy
  module GenerativeAi
    module LangDetect
      class Updater
        ENTITY_MAP = {
          ticket: {
            model: Helpdesk::Ticket,
            update_method: :update_ticket_lang,
            id: :display_id
          },
          ticket_note: {
            model: Helpdesk::Note,
            update_method: :update_detected_lang,
            id: :id
          },
          ticket_summary: {
            model: Helpdesk::Ticket,
            update_method: :update_summary_lang,
            id: :display_id
          },
          ticket_resolution_note: {
            model: Helpdesk::Ticket,
            update_method: :update_resolution_lang,
            id: :display_id
          }
        }.with_indifferent_access

        def initialize(message:)
          @message = message
        end

        def call
          return if skip_manual_override?
          return unless entity && obj
          obj.public_send(update_method, value)
        end

        private

        def skip_manual_override?
          return false unless @message.dig(:ref, :entity)&.to_sym == :ticket && entity
          return false unless Account.current&.ai_copilot_translation_ux_improvements?
          change = obj&.schema_less_ticket&.detected_languages_change

          change.is_a?(Hash) && (change[:ticket].present? || change['ticket'].present?)
        end

        def value
          return Language::UNSUPPORTED if ContactConstants::LANGUAGES.exclude?(@message[:detected_language]) || (Account.current.itsm_lang_detection_reliability_check? && !@message[:is_reliable])
          @message[:detected_language]
        end

        def update_method
          entity[:update_method]
        end

        def obj
          @obj ||= model.find_by(entity[:id] => model_id)
        end

        def model
          entity[:model]
        end

        def entity
          ENTITY_MAP[@message[:ref][:entity]]
        end

        def model_id
          @message[:ref][:entity_id]
        end
      end
    end
  end
end
