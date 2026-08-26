# frozen_string_literal: true

module FormService
  module Attachment
    module ModelMethods
      extend ActiveSupport::Concern

      def attachment_data(field, view: :custom_attachment_field)
        Helpdesk::AttachmentBlueprint.render_as_hash(attachments_for(field), view: view)
      end

      def attachment_data_as_links(field)
        custom_attachments = attachments_for(field)
        return nil if custom_attachments.empty?
        liquidize_field_attachments(custom_attachments)
      end

      # Tracks which columns had attachment changes. Value can be {} or { added: [file_names] }; used so RequestedItem pushes and activity shows only added names.
      def field_attachments_central_changes
        @field_attachments_central_changes ||= {}
      end

      def field_attachments_changed?
        field_attachments_central_changes.present?
      end

      def attachment_file_names(field)
        custom_attachments = attachments_for(field)
        return if attachments_for(field).empty?
        custom_attachments.map(&:content_file_name).join(', ')
      end

      private

      def attachments_for(field)
        field_attachments.where(parent_type: field.column_name)
      end

      def liquidize_field_attachments(attachments)
        attachments.each.with_index.map do |a, i|
          url_hash = {
            host: ticket.portal_host,
            protocol: ticket.url_protocol
          }
          url = Rails.application.routes.url_helpers.helpdesk_attachment_url(a, url_hash)
          "#{i + 1}. <a href='#{url}'>#{a.content_file_name}</a>"
        end.join('<br />')
      end

      # value can be nil, String (e.g. "123,456" from support portal), or Array. Once we have an array, elements are integer ids.
      def parse_attachment_ids(value)
        return [] if value.nil?
        value = value.is_a?(Array) ? value : value.split(',')
        Array(value).filter_map { |v| Integer(v) rescue nil }.reject(&:zero?)
      end

      def set_attachment_field_value(field, attributes)
        new_ids = parse_attachment_ids(attributes[field.name])
        current_ids = attachments_for(field).ids.map(&:to_i)

        ids_to_deassociate = current_ids - new_ids
        ids_to_associate = new_ids - current_ids

        deassociate_attachments(ids_to_deassociate)
        associate_attachments(ids_to_associate, field)
      end

      def deassociate_attachments(ids)
        return unless ids.any?
        attachments = Account.current.attachments.where(id: ids)
        attachments.group_by(&:parent_type).each_key do |column_name|
          next if column_name.blank?
          field_attachments_central_changes[column_name] ||= {}
        end
        attachments.destroy_all
      end

      def associate_attachments(ids, field)
        return unless ids.any?
        attachments_to_associate = Account.current.attachments.where(id: ids).to_a
        added_hashes = Helpdesk::AttachmentBlueprint.render_as_hash(attachments_to_associate, view: :custom_attachment_field_changes)
        attachments_to_associate.each do |att|
          att.parent_type = field.column_name
          att.attachable = self
          field_attachments << att
        end
        field_attachments_central_changes[field.column_name] = { added_attachment_hashes: added_hashes } if added_hashes.present?
      end

      def attachment_objects(field)
        field_attachments.where(parent_type: field.column_name)
      end
    end
  end
end
