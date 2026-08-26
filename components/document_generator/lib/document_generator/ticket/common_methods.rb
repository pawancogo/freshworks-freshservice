# frozen_string_literal: true
module DocumentGenerator
  module Ticket
    module CommonMethods
      include CloudFilesHelper
      include DateTimeFormatter

      TICKET_URL = '/helpdesk/tickets/%{service_request_id}'
      VISIBLE_SR_ITEM_FIELDS = 'ticket.visible_service_item_fields'
      SR_ITEM_FIELDS = 'ticket.service_item_fields'

      def document_template_properties(requested_item, service_request, template_key: nil)
        I18n.with_locale(service_request.requester.language.to_sym) do
          render_hash = build_render_hash(requested_item, service_request)

          {
            doc_template_props: resolve_placeholder_properties(requested_item, service_request, render_hash:, template_key:),
            esign_props: resolve_signature_properties(requested_item, service_request, render_hash:)
          }
        end
      end

      def resolve_placeholder_properties(requested_item, service_request, render_hash: build_render_hash(requested_item, service_request), template_key: nil)
        I18n.with_locale(service_request.requester.language.to_sym) do
          mapping = map_template_with_item_config(requested_item, template_key:)
          resolved_placeholder_mapping(service_request, render_hash, mapping, requested_item, template_key:)
        end
      end

      def map_template_with_item_config(requested_item, template_key: nil)
        use_field_names = template_key == 'field_name'
        if use_field_names
          document_template_form_fields = requested_item.item.document_template&.form&.fields || []
          item_template_field_mappings = requested_item.item.template_field_mappings

          document_template_form_fields.each_with_object({}) do |form_field, result|
            field_name = form_field.name
            result[field_name] = item_template_field_mappings[field_name] || {}
          end
        else
          document_template_placeholders = requested_item.item.document_template.placeholders
          document_template_placeholders.index_with { |placeholder| requested_item.item.placeholder_mappings[placeholder]&.first || "" }
        end
      end

      def resolve_signature_properties(requested_item, service_request, render_hash: build_render_hash(requested_item, service_request))
        configs = requested_item.item.configs

        I18n.with_locale(service_request.requester.language.to_sym) do
          requested_item.item.document_template.signature_info.map do |signer|
            mapped_signature = configs['signature_list'].find { |s| s['label'] == signer['name'] } || {}
            signature_info = { label: signer['name'], signeeName: mapped_signature['signeeName'], signeeEmail: mapped_signature['signeeEmail'] }.with_indifferent_access
            resolved_placeholder_mapping(service_request, render_hash, signature_info, requested_item)
          end
        end
      end

      def build_render_hash(requested_item, service_request)
        render_hash = {
          'ticket' => service_request,
          'service_desk_name' => Account.current.portal_name,
          'current_date' => formated_date(Time.zone.now, {format: :short_day_with_week, include_year: true}),
          'item' => requested_item.item,
          'custom_field' => catalog_item_data_field_translation(requested_item),
          'requestor' => service_request.requester,
          'current_date_and_time' => Time.zone.now.strftime(Account.current.date_type(:short_day_with_time_and_zone)),
          'current_date_and_time_iso' => current_date_and_time_in_iso,
          'rendering_context' => 'document'  # Set context for RTE sanitization in TicketDrop
        }
        render_hash.update({'approval' => service_request.get_final_approval}) if service_request.respond_to?(:approvals)
        render_hash
      end

      def catalog_item_data_field_translation(requested_item)
        custom_fields_hash = requested_item.custom_fields_hash(context: :document)
        requested_item.item.fields.each do |field|
          strip_field_name_id = field.name.gsub(/_\d+\z/, '')
          next unless field.field_type == 'custom_date' && custom_fields_hash[strip_field_name_id].present?
          custom_field = custom_fields_hash[strip_field_name_id]
          format = custom_field.respond_to?(:hour) ? :short_day_with_time : :short_day_with_week
          custom_fields_hash[strip_field_name_id] = formated_date(Time.zone.parse(custom_field.to_s), {format: format, include_year: true})
        end
        custom_fields_hash
      end

      def document_resolve_and_generate(requested_item, resolved_properties = {}, preview_code = nil, template_key: nil)
        doc_preview_file = document_resolve_placeholder(requested_item, resolved_properties, preview_code, template_key: template_key)
        document_generate_pdf(requested_item, doc_preview_file, preview_code: preview_code)
      end

      def document_resolve_placeholder(requested_item, resolved_properties = {}, preview_code = nil, template_key: nil)
        resolved_sanitized_properties = resolved_properties.transform_values do |prop_value|
          if prop_value.is_a?(Hash)
            prop_value.transform_keys { |k| k.is_a?(Symbol) ? k.to_s : k }
          elsif prop_value.is_a?(String)
            RailsFullSanitizer.sanitize(prop_value)
          else
            prop_value
          end
        end
        resolve_placeholder_args = {
          generator_type: 'docx',
          preview_code:,
          resolved_properties: resolved_sanitized_properties,
          attachment_id: requested_item.item.document_template&.attachment&.id,
          parent_entity: requested_item,
          template_key:
        }
        doc_preview_file = DocumentGenerator::ResolvePlaceholders.new(resolve_placeholder_args)
        doc_preview_file.resolve_placeholders(requested_item)
        doc_preview_file
      end

      def document_generate_pdf(requested_item, doc_preview_file, preview_code: nil)
        args = {
          attachment_id: doc_preview_file.draft_attachment.id,
          preview_code:,
          generator_type: 'pdf',
          parent_entity: requested_item
        }
        DocumentGenerator::GeneratePdf.new(args).generate_pdf
      end

      # :nocov:
      def create_document_reply(requested_item)
        note = Account.current.notes.build(reply_note_attrs)
        note.notable = service_request
        if attachment
          note.validate_attachment_size({content: attachment.content})
          note.attachments = [attachment] unless Account.current.esm_doc_list_view_m1?
        end
        unpublished_requested_document = requested_item.requested_documents.active.unpublished.last
        note.link_document(unpublished_requested_document)
        note.save_note
        unpublished_requested_document.update!(req_document_attrs.merge(note_id: note.id, status: :completed)) # TODO: note_id update can be removed if esm_doc_list_view_m1 is enabled
      end
      # :nocov:

      def update_requested_item
        requested_item.update({ stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] })
      end

      private

      def current_date_and_time_in_iso
        BaseDrop.new({}).date_in_iso(Time.zone.now)
      end

      def resolved_placeholder_mapping(service_request, render_hash, props = {}, requested_item = nil, template_key: nil)
        DocumentGenerator::Services::PropertyResolver.new(
          service_request,
          render_hash,
          props,
          requested_item: requested_item,
          template_key: template_key
        ).resolve_mapping
      end

      # Reply note attribute methods
      def reply_note_attrs
        email_attributes = @requester_note_meta.blank? ? default_email_attrs : email_attrs
        note_attrs = {
          note_body_attributes: note_body_attrs,
          private: false,
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'],
          user_id: Account.current.system_user_from_cache.id,
        }.merge!(email_attributes)
        note_attrs
      end

      def note_body_attrs
        template = @requester_note_body.presence || default_requester_email_content
        note_body_attrs = {}
        note_body_attrs[:body_html] = template
        note_body_attrs
      end

      def req_document_attrs
        {
          template_id: requested_item.item.document_template.id,
          requested_item_id: requested_item.id,
          active: true
        }
      end

      def default_requester_email_content
        resolved_portal = if Account.current.multiple_portals_itsm_enabled?
          ::Email::PortalResolver.resolve(
            resolution_type: :requester,
            recipient: service_request.requester,
            workspace: service_request.workspace,
            source_portal: service_request.try(:portal)
          )
        end
        base_url = resolved_portal&.full_url || Account.current.full_url
        ticket_link = base_url + TICKET_URL % { service_request_id: service_request.display_id }
        return I18n.t('js_translations.document_template.reply_template',  requester: service_request.requester.name, ticket_link: ticket_link )
      end

      def default_email_attrs
        {
          from_email: service_request.friendly_reply_email,
          to_emails: service_request.requester.email,
          cc_emails: service_request.cc_email_hash && @service_request.cc_email_hash[:cc_emails],
          bcc_emails: service_request.workspace.bcc_email&.split(/[,\s]+/) || []
        }
      end
    end
  end
end
