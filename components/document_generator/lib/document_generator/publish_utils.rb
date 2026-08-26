# frozen_string_literal: true

module DocumentGenerator
  module PublishUtils
    module_function

    def publish_document(document)
      service_request = document.requested_item.service_request
      note = service_request.notes.build(reply_note_attributes(service_request, document))
      attachment = document.draft_attachments.reload.first
      note.validate_attachment_size(content: attachment.content)
      note.attachments = [attachment] unless Account.current.esm_doc_list_view_m1?
      note.link_document(document)
      note.save_note!
      document.update(note_id: note.id, status: :completed)  # TODO: note_id update can be removed if esm_doc_list_view_m1 is enabled
    end

    def reply_note_attributes(service_request, document)
      {
        note_body_attributes: {
          body_html: body_html(service_request, document)
        },
        private: false,
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'],
        user_id: Account.current.system_user_from_cache.id
      }.merge(email_attributes(service_request, document))
    end

    def default_requester_email_content(service_request)
      ticket_link = Account.current.full_url + DocumentGenerator::Ticket::CommonMethods::TICKET_URL % { service_request_id: service_request.display_id }
      I18n.with_locale(service_request.requester.language.to_sym) do
        I18n.t('js_translations.document_template.reply_template', requester: service_request.requester.name, ticket_link: ticket_link)
      end
    end

    def body_html(service_request, document)
      document.signature_meta['body'].presence || default_requester_email_content(service_request)
    end

    def email_attributes(service_request, document)
      document.signature_meta.present? ? custom_email_attributes(service_request, document.signature_meta) : default_email_attributes(service_request)
    end

    def default_email_attributes(service_request)
      {
        from_email: service_request.friendly_reply_email,
        to_emails: service_request.requester.email,
        cc_emails: service_request.cc_email_hash && service_request.cc_email_hash[:cc_emails],
        bcc_emails: service_request.workspace.bcc_email&.split(/[,\s]+/) || []
      }
    end

    def custom_email_attributes(service_request, signature_meta)
      {
        from_email: signature_meta['from_email'],
        to_emails: service_request.requester.email,
        cc_emails: signature_meta['cc_emails'],
        bcc_emails: signature_meta['bcc_emails']
      }
    end
  end
end
