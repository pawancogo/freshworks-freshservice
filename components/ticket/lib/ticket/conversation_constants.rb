module Ticket::ConversationConstants
  # ControllerConstants
  CREATE_ARRAY_FIELDS = ['notify_emails', 'attachments'].freeze
  REPLY_ARRAY_FIELDS = %w(cc_emails bcc_emails attachments).freeze
  UPDATE_ARRAY_FIELDS = %w(notify_emails attachments).freeze
  FORWARD_ARRAY_FIELDS = %w(cc_emails bcc_emails attachments).freeze
  REPLY_DOCUMENT_ARRAY_FIELDS = REPLY_ARRAY_FIELDS
  ADMIN_SUPPORTED_FIELDS = %w(created_at updated_at).freeze
  REPLY_FIELDS = %w(body user_id from_email).freeze | REPLY_ARRAY_FIELDS
  CREATE_FIELDS = %w(body private incoming user_id).freeze | CREATE_ARRAY_FIELDS
  UPDATE_FIELDS = %w(body).freeze | (UPDATE_ARRAY_FIELDS - ['notify_emails'])
  REPLY_PRIVATE_FIELDS = [:add_to_related, :send_survey, :send_sm_link, :cloud_attachments, :shared_attachments, :channel, :private_note_reply, :notify_emails, :full_text, :translate_reply, :translated_body, :detected_lang, :response_suggested, :acknowledgement_generated, :more_info_generated, :followup_generated, :confirm_resolution_generated, :conversation_from_summary, :freddy_message_id, helpdesk_ticket: {}] | REPLY_FIELDS
  CREATE_PRIVATE_FIELDS = [:body, :private, :cloud_attachments, :shared_attachments, :channel, :conversation_from_summary, helpdesk_ticket:{}] | CREATE_ARRAY_FIELDS
  CREATE_COLLAB_NOTE_ARRAY_FIELDS = CREATE_ARRAY_FIELDS
  CREATE_COMMUNICATION_NOTE_ARRAY_FIELDS = CREATE_ARRAY_FIELDS
  UPDATE_PRIVATE_FIELDS = %w(private notify_emails cloud_attachments shared_attachments conversation_from_summary).freeze | UPDATE_FIELDS
  FORWARD_PRIVATE_FIELDS = %w(body user_id from_email notify_emails cloud_attachments shared_attachments private private_note_forward conversation_id conversation_from_summary).freeze | FORWARD_ARRAY_FIELDS
  CREATE_COLLAB_NOTE_FIELDS = [:post_to_collab_thread, conversation_thread_info: [:thread_id, :thread_url, :channel_name, :context_id, :context, :tool, :note_action_type, :summary_text, :group_id]]

  REPLY_DOCUMENT_PRIVATE_FIELDS = REPLY_FIELDS | [requested_document_attributes: [:active, :template_id, :requested_item_id]]
  CONVERSATION_INDEX_FIELDS = %w(order_by order_type include offset page_token).freeze

  MAX_INCLUDE = 10
  DEFAULT_ORDER_BY = :created_at
  DEFAULT_SUB_ORDER_BY = :id
  DEFAULT_ORDER_TYPE = :desc
  ALLOWED_ORDER_BY = %w(created_at updated_at).freeze
  ALLOWED_ORDER_TYPE = %w(asc desc).freeze
  SIDE_LOADING = %w(user feedback phone)
  INCLUDE_PRELOAD_MAPPING = { 'feedback' => :survey_result, 'phone' => :phone_call }

  TYPE_FOR_ACTION = {
    'create' => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
    'create_collab_note' => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['contextual_collab_note'],
    'reply'  => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
    'forward' => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['forward_email'],
    'reply_document' => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document']
  }.freeze

  LOAD_OBJECT_EXCEPT = [:reply, :forward, :fetch_conversations, :ticket_conversations, :get_reply_draft, :save_reply_draft, :clear_reply_draft, :reply_template, :reply_ai_options, :forward_template, :freshdesk_ticket_conversations, :reply_document, :create_collab_note].freeze

  PIPE_REPLY_FIELDS  = REPLY_FIELDS | %w( created_at updated_at )
  PIPE_CREATE_FIELDS = CREATE_FIELDS | %w( created_at updated_at )
   
  ATTRIBUTES_TO_BE_STRIPPED = %w(notify_emails cc_emails bcc_emails).freeze

  # Denotes the email fields in notes.
  EMAIL_FIELDS = [:notify_emails, :cc_emails, :bcc_emails].freeze

  # Wrap parameters args
  WRAP_PARAMS = [:conversation, exclude: [], format: [:json, :multipart_form]].freeze

  ALLOWED_CONTENT_TYPE_FOR_ACTION = {
    create: [:json, :multipart_form],
    update: [:json, :multipart_form],
    reply: [:json, :multipart_form]
  }.freeze

  NOTE_ACTION_TYPE = %w[CONVERSATION_NOTE SUMMARY_NOTE]
  EDIT_CONVERSATION_ACTIONS = [:destroy, :restore]
end.freeze
