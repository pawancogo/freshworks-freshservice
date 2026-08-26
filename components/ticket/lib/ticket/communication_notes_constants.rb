# frozen_string_literal: true

module Ticket
  module CommunicationNotesConstants
    COMMUNICATION_CHANNEL_META_INFO_TRANSCRIPT_COUNT = 'transcript_count'
    COMMUNICATION_CHANNEL_DEFAULT_ZOOM_ATTACHMENTS = "Attachments from zoom meetings"
    COMMUNICATION_CHANNEL_META_INFO_TRANSCRIPTS = 'transcript'
    COMMUNICATION_CHANNEL_META_INFO_SUMMARY = 'summary'
    CREATE_ARRAY_FIELDS = %w[notify_emails attachments].freeze
    NOTE_ACTION_TYPE = %w[CONVERSATION_NOTE SUMMARY_NOTE]
    ATTRIBUTES_TO_BE_STRIPPED = %w[notify_emails cc_emails bcc_emails].freeze
    EMAIL_FIELDS = [:notify_emails, :cc_emails, :bcc_emails].freeze
    CREATE_FIELDS = [:body, :private, :cloud_attachments, :shared_attachments, :id, :user_id, :channel_title, :context_id, :type, :context, :channel, :note_text, :module_id, :notify_emails, :cc_emails, :bcc_emails, :to_emails, :communication_id, :note_action_type, :body_html, :source, :helpdesk_ticket] | CREATE_ARRAY_FIELDS
  end
end
