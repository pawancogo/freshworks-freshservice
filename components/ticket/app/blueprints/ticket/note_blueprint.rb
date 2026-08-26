# frozen_string_literal: true
module Ticket
  class NoteBlueprint < ::ApplicationBlueprint
  extend Ticket::ReplyAiOptionsBlueprintHelper

  view :associated_skeleton do
    fields :private, :incoming, :source, :source_name, :deleted, :user_id
    field :notable_id, name: :ticket_id
    field :category_name, name: :category
  end

  view :central_heavy_fields do
    fields :from_email, :to_emails, :cc_emails, :bcc_emails, :body, :body_html, :workspace_id
    field :iris_users, unless: ->(obj, _opt) { obj.notable_type.eql?(Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL) }
    field :body_truncated do |obj|
      obj.body_html.length > 10000
    end
    field :body_text_truncated do |obj|
      obj.body.length > 10000
    end
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
    association :notable, name: :ticket, blueprint: ::Ticket::TicketBlueprint, view: :associated_skeleton_extended
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
  end

  view :channel_reply do
    field :human_display_id do |obj|
      obj.notable.human_display_id
    end
    field :body do |obj|
      obj.body.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)
    end
    field :truncated_translated_body, name: :translated_body
    fields :translated_lang, :detected_lang
  end

  view :channel_notification do
    include_view :channel_reply
    field :display_id do |obj|
      obj.notable.display_id
    end
    field :subject do |obj|
      obj.notable.subject
    end
  end

  view :support_base do
    fields :id, :created_at, :updated_at, :body_html, :translated_body_html
    field :attachments do |note|
      Helpdesk::AttachmentBlueprint.render_as_json(note.all_attachments, view: :support)
    end
  end

  view :support do
    include_view :support_base
    field :cc_emails
    association :user, view: :support, blueprint: UserBlueprint
    association :cloud_files, view: :public_api, blueprint: Helpdesk::CloudFileBlueprint
    field :source
  end

  view :channel_approval_note do
    field :human_display_id do |obj|
      obj.notable.human_display_id
    end
    field :body do |obj|
      obj.body.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)
    end
    field :subject do |obj|
      obj.notable.subject
    end
  end

  view :api_skeleton do
    fields :id, :user_id, :to_emails
    field :body_html, name: :body
    field :body, name: :body_text
    field :ticket_id do |_obj, options|
      options[:ticket_id]
    end
    fields :created_at, :updated_at
  end

  view :api_show do
    include_view :api_skeleton
    fields :incoming, :private, :support_email
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :api_reply do
    include_view :api_skeleton
    fields :from_email, :cc_emails, :bcc_emails
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :api_index do
    include_view :api_skeleton
    fields :incoming, :private, :support_email, :source
    fields :from_email, :cc_emails, :bcc_emails
    association :all_attachments, name: :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
    field :requested_document, if: ->(_note, _options) { Account.current&.esm_doc_list_view_m1? && _note.requested_document_id.present? } do |note, options|
      note.serialize_requested_document(is_private_api: options[:is_private_api])
    end
  end

  view :private_api_index do
    include_view :api_index
    association :all_attachments, name: :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, view: :private_api, blueprint: Helpdesk::CloudFileBlueprint
    fields :dropped_cc_emails, :quoted_text_html, :detected_lang, :translated_lang
    field :phone_call_data, if: ->(_obj, options) { _obj.phone_call.present? && options[:select_fields].include?(:phone) }
    field :email_conversation_failure?,  name: :email_conversation_failure
    field :requested_document, if: ->(_note, _options) { Account.current&.esm_doc_list_view_m1? && _note.requested_document_id.present? } do |note, options|
      note.serialize_requested_document(is_private_api: options[:is_private_api])
    end
    association :user, view: :private_note_show, blueprint: UserBlueprint, if: ->(_obj, options) { options[:select_fields].include?(:user) }
    transform ::Ticket::SurveyResultTransformer
  end

  view :private_api_skeleton do
    fields :source, :quoted_text_html
    association :user, view: :private_note_show, blueprint: UserBlueprint
    association :all_attachments, name: :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :private_api_show do
    include_view :api_skeleton
    include_view :private_api_skeleton
    fields :incoming, :private, :support_email
    association :notable, name: :ticket, blueprint: ::Ticket::TicketBlueprint, view: :private_api_show, if: ->(_obj, options) { options[:send_and_set] }
  end

  view :private_api_reply do
    include_view :api_skeleton
    include_view :private_api_skeleton
    fields :from_email, :cc_emails, :bcc_emails, :private, :translated_lang
    association :notable, name: :ticket, blueprint: ::Ticket::TicketBlueprint, view: :private_api_reply_show
  end

  view :private_api_send_and_set_reply do
    include_view :private_api_reply
    association :notable, name: :ticket, blueprint: ::Ticket::TicketBlueprint, view: :private_api_show
  end

  view :private_api_forward do
    include_view :api_skeleton
    include_view :private_api_skeleton
    fields :from_email, :cc_emails, :bcc_emails, :private
  end

  view :ticket_template do
    field :cc_emails do |ticket|
      ticket.notes.visible.exclude_source('meta').present? ? ticket.current_cc_emails : ticket.reply_to_all_emails
    end
    field :bcc_email, name: :bcc_emails do |ticket|
      bcc_list = ticket&.workspace&.bcc_email
      bcc_list.blank? ? [] : bcc_list.split(/[,\s]+/)
    end
    field :quoted_text do |_ticket, options|
      options[:quoted_text]
    end
  end

  view :reply_template do
    include_view :ticket_template
    field :template do |_ticket, options|
      options[:template]
    end
    field :resolved_portal_url, if: ->(_ticket, options) { options[:resolved_portal].present? } do |_ticket, options|
      options[:resolved_portal].full_url
    end
    field :show_survey_monkey do |ticket|
      Integrations::SurveyMonkey.show_surveymonkey_checkbox?(ticket.account)
    end
    field :show_satisfaction_survey, if: -> (_ticket, _options) { !Account.current.csat_survey_serv? } do |ticket|
        survey = Survey.matching_survey(ticket, Survey::SPECIFIC_EMAIL_RESPONSE)
        survey.present? ? survey.can_send_v4?(ticket, Survey::SPECIFIC_EMAIL_RESPONSE) : false
    end
    field :response_suggested do |ticket|
      ticket.response_suggestion_info[:generated]
    end
    field :generated_freddy_response do |ticket|
      ticket.generated_freddy_response
    end
    field :csat_survey, if: -> (ticket, options) { Account.current.csat_survey_serv? && Csat::SurveyMatcher.can_send?(ticket) && !::Csat::SurveyTrigger.match_survey(options[:template]) } do |ticket|
      Csat::SurveyMatcher.call(action: :fetch_matched_survey, params: { evaluate_on: ticket, send_while: Csat::SurveyTrigger::SPECIFIC_EMAIL_RESPONSE})&.first&.survey_hash
    end
  end

  view :forward_template do
    include_view :ticket_template
    exclude :cc_emails
    association :all_attachments, name: :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :associated_skeleton
  end

  view :note_forward_template do
    field :bcc_email do |note|
      note.notable.account.bcc_email.blank? ? [] : note.notable.account.bcc_email.split(/[,\s]+/)
    end
    field :quoted_text do |_note, options|
      options[:quoted_text]
    end
    association :all_attachments, name: :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :associated_skeleton
  end

  view :private_note_forward do
    include_view :note_forward_template
    excludes :bcc_email
  end

  view :private_note_reply do
    field :quoted_text do |_note, options|
      options[:quoted_text]
    end
    field :notify_emails
    fields :cc_emails, :bcc_emails, :dropped_cc_emails
  end

  view :public_api_view do
    fields :id, :body, :body_html, :incoming, :private,
           :created_at, :updated_at, :user_id, :source, :source_name,
           :cc_emails, :from_email, :to_emails, :bcc_emails
    association :attachments, view: :support, blueprint: Helpdesk::AttachmentBlueprint
    association :cloud_files, view: :public_api, blueprint: Helpdesk::CloudFileBlueprint
    association :user, view: :support, blueprint: UserBlueprint, if: ->(_obj, options) { options[:select_fields].include?(:user) }
    field :requested_document, if: ->(note, _options) { note.requested_document_id.present? } do |note, _options|
      note.serialize_requested_document(is_private_api: false)
    end
  end

  view :table_ui_note_hover_card do
    include_view :api_skeleton
    excludes :to_emails, :body
    fields :incoming, :private, :source
    field :kind, name: :note_type
    association :user, view: :support, blueprint: UserBlueprint
    field :body_text do |object, _options|
      # Remove HTML from body_text using Nokogiri
      Nokogiri::HTML(object.body).text
    end
  end

  view :ticket_show do
    include_view :public_api_view
    excludes :cloud_files, :user, :source_name, :body_html
    field :ticket_id do |obj|
      obj.notable.display_id
    end
    field :body_html, name: :body
    field :body, name: :body_text
    field :support_email
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_attachments
  end

  # Slack Notfications
  view :service_bot_ticket_note do
    field :kind, name: :note_type
    field(:note_type_text) { |note, _options| I18n.t("answer_bot.slack.note_kind.#{note.kind}") }
    field(:body) { |note, _options| note.body.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE) }
    field(:body_html) { |note, _options| note.body_html }
    fields :translated_lang, :detected_lang
    field :truncated_translated_body, name: :translated_body
    field(:notable) { |note, options| note.notable.as_blueprint(view: :service_bot_base, options: options[:options]) }
  end

  view :freshdesk_ticket_note do
    fields :id, :body, :body_html, :incoming, :private, :created_at, :updated_at, :cc_emails, :from_email, :to_emails, :bcc_emails, :user_name, :user_id
    field :source_name, name: :source
    association :attachments, view: :private_api, blueprint: Helpdesk::AttachmentBlueprint
  end

  view :ember_fd_ticket_note do
    fields 'id', 'requester', 'body', 'updated_at', 'attachments', 'private', 'source', 'ticket_id'
  end

  view :reply_ai_options do
    field(:follow_up) { |ticket| follow_up?(ticket) }
    field(:response_suggested) { |ticket| response_suggested?(ticket) }
    field(:first_response) { |ticket| first_response?(ticket) }
  end
  end
end
