# frozen_string_literal: true

class Helpdesk::Note
  module Associations
     extend ActiveSupport::Concern

  included do
    belongs_to_account

    belongs_to :notable, polymorphic: true

    delegate :deleted, :responder_id, :group_id, :spam, :requester_id, :department_id, 
      to: :notable, allow_nil: true, prefix: true

    has_one :phone_call, -> { where(installed_application_id: ::Account.current.freshcaller_account.try(:id)) }, class_name: 'Integrations::IntegratedResource',as: 'local_integratable', 
    dependent: :destroy#should be used only if freshcaller_account.present?  

    belongs_to :user

    has_many_attachments

    has_many :inline_attachments, -> { where(attachable_type: "Note::Inline") }, class_name: "Helpdesk::Attachment", 
      foreign_key: "attachable_id", dependent: :destroy

    has_many :outgoing_email_failures, class_name: 'OutgoingEmailFailure', as: 'failable', dependent: :delete_all

    has_many_cloud_files
          
    has_one :survey_remark, foreign_key: 'note_id', dependent: :destroy

    has_one :survey_result, foreign_key: 'remark_note_id', dependent: :nullify

    has_one :note_body, -> { ::Helpdesk::NoteBody.default_select }, 
      class_name: 'Helpdesk::NoteBody', dependent: :destroy, autosave: false
    accepts_nested_attributes_for :note_body

    has_one :note_lite_body, -> { ::Helpdesk::NoteBody.lite_select }, class_name: 'Helpdesk::NoteBody'

    has_one :schema_less_note, -> {
      ::Helpdesk::SchemaLessNote.default_select
    }, class_name: 'Helpdesk::SchemaLessNote', foreign_key: 'note_id', autosave: true, dependent: :destroy

    def schema_less_note
      super || build_schema_less_note
    end

    [:from_email, :to_emails, :cc_emails, :bcc_emails, :header_info, :category, :response_time_in_seconds, 
      :response_time_by_bhrs, :agent_resp_time_by_bhrs, :email_config_id, :email_config, :subject, :quoted_text_flag, :conversation_from_summary, :detected_lang, :translated_lang,
      :conv_store_id, :intent_response_info, :freddy_message_id].each do |field|
      delegate field, :"#{field}=", to: :schema_less_note
    end
    delegate :cc_emails_hash, :conversation_from_summary?, to: :schema_less_note

    has_one :requested_document, class_name: 'Catalog::RequestedDocument'
    accepts_nested_attributes_for :requested_document
  end
  end
end