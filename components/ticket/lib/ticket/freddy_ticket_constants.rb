# frozen_string_literal: true
module Ticket
  module FreddyTicketConstants
    INITIATING_CHANGES = {
      allowed_include_params: %w(requester)
    }
    REDIS_KEYS = {
      response_suggester: 'ticket_details_response_suggester_v2_%{account_id}_%{ticket_display_id}_%{user_id}',
      ticket_summary: 'ticket_details_summary_v2_%{account_id}_%{ticket_display_id}',
      resolved_similar_tickets_summary: 'resolved_similar_tickets_summary_%{account_id}_%{ticket_display_id}_%{user_id}_%{resolved_ids_hash}',
      ticket_resolution_notes: 'ticket_details_resolution_summary_v2_%{account_id}_%{ticket_display_id}',
      post_incident_report: 'ticket_post_incident_report_%{account_id}_%{ticket_display_id}',
      follow_up: 'ticket_follow_up_%{account_id}_%{ticket_display_id}',
      confirm_resolution: 'ticket_confirm_resolution_%{account_id}_%{ticket_display_id}',
      acknowledgement: 'ticket_acknowledgement_%{account_id}_%{ticket_display_id}',
      more_info: 'ticket_more_info_%{account_id}_%{ticket_display_id}',
      response_suggester_user_ids: 'ticket_response_suggester_user_ids_%{account_id}_%{ticket_display_id}',
      resolved_similar_ticket_ids: 'resolved_similar_ticket_ids_%{account_id}_%{user_id}',
      closed_initiating_change_ids: 'closed_initiating_change_ids_%{account_id}_%{user_id}'
    }
    RTS_CHANNEL = {
      response_suggester: 'fs_ticket_details_response_suggester_%{ticket_display_id}_%{user_id}',
      resolved_similar_tickets_summary: 'fs_resolved_similar_tickets_summary_%{account_id}_%{ticket_display_id}_%{user_id}',
      follow_up: 'fs_ticket_details_follow_up_%{ticket_display_id}_%{user_id}',
      confirm_resolution: 'fs_ticket_details_confirm_resolution_%{ticket_display_id}_%{user_id}',
      acknowledgement: 'fs_ticket_details_acknowledgement_%{ticket_display_id}_%{user_id}',
      more_info: 'fs_ticket_details_more_info_%{ticket_display_id}_%{user_id}',
      ticket_summary: 'fs_ticket_details_summary_%{ticket_display_id}',
      ticket_resolution_notes: 'fs_ticket_resolution_notes_%{ticket_display_id}',
      collab_conversation_summary: 'fs_contextual_collab_conversation_summary_%{ticket_display_id}_%{user_id}'
    }
    PERMITTED_FIELDS = {
      response_suggester: [
        :articles,
        :groups,
        :target_lang,
        {
          filtered_articles:
            {
              agent: [:id],
              requester: [:id]
            }
        }
      ],
      ticket_summary: %i(regenerate detailed),
      resolved_similar_tickets_summary: %i(resolved_ticket_ids channel_name),
      ticket_resolution_notes: %i(regenerate),
      follow_up: %i(target_lang intent),
      confirm_resolution: %i(target_lang intent),
      acknowledgement: %i(target_lang intent),
      more_info: %i(target_lang intent)
    }
    RESPONSE_SUGGESTER_KEY_EXPIRY = 15.minutes.to_i
    RESOLVED_SIMILAR_TICKETS_SUMMARY_EXPIRY = 15.minutes.to_i
    METADATA_CACHE_EXPIRY = 15.minutes.to_i
    CALLBACK_CONTEXT_TYPE = {
      response_suggester: 'response_suggester',
      ticket_summary: 'ticket_summary',
      ticket_resolution_notes: 'ticket_resolution_notes',
      conversation_summary: 'conversation_summary',
      follow_up: 'follow_up',
      confirm_resolution: 'confirm_resolution',
      acknowledgement: 'acknowledgement',
      more_info: 'more_info'
    }
    MIN_SUMMARY_WORDS = 100
    SUMMARY_CONTENT_BYTESIZE = 24000
    S3_CONTEXT_BYTESIZE = 20 * 1024 * 1024
    RESPONSE_SUGGESTER_BYTESIZE = 65536
    CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE = 22000
    PRESIGNED_URL_EXPIRY = 5.minutes.to_i
    ATTACHMENT_LIMIT = 100
    INTENT_BASED_KEYS = [:follow_up, :confirm_resolution, :acknowledgement, :more_info]
    SUMMARY_TYPE = {
      detailed: 'detailed',
      brief: 'brief',
      resolution: 'resolution'
    }
    LANGUAGE_MAPPING = {
      'pt-BR' => 'pt',
      'es-LA' => 'es-MX',
      'sv-SE' => 'sv'
    }
    FREDDY_ENDPOINT_PRIVILEGES = {
      solution_articles: [:manage_tickets, :reply_suggester],
      generate_ticket_summary: [:manage_tickets, :ticket_summary_generator],
      generate_article_summary: [:manage_tickets, :reply_suggester],
      generate_copilot_report: [:manage_tickets],
      generate_resolution_notes: [:manage_tickets, :resolution_notes_generator],
      field_suggestion: [:edit_ticket_properties, :ticket_field_suggester],
      reply_suggestion: [:manage_tickets, :reply_suggester],
      resolved_similar_tickets_summary: [:manage_tickets, :similar_incident_suggester]
    }
    def self.target_language(lang)
      lang = lang.presence || I18n.default_locale.to_s
      LANGUAGE_MAPPING.fetch(lang, lang)
    end
  end
end
