# frozen_string_literal: true

module RequesterTimeline
  module Entities
    class Document < Base
      def batch_fetch(ids)
        Catalog::RequestedDocument
          .where(id: ids, account_id: Account.current.id)
          .includes(:owner, :attachment)
          .index_by(&:id)
      end

      def accessible?(agent, document)
        document.viewable?(agent)
      end

      def display_event_type = 'document_generate'

      def build_event_data(raw_event, document, agent)
        has_access = accessible?(agent, document)
        build_document_hash(document, raw_event, has_access)
      end

      def build_deleted_event_data(raw_event)
        {
          has_access: false,
          deleted: true,
          attachment: {
            name: raw_event.dig(:content, :associations, :attachment, :name)
          },
          generated_at: raw_event[:timestamp].to_s
        }.compact
      end

      private

      def build_document_hash(document, raw_event, has_access)
        hash = RequestedDocumentBlueprint.render_as_hash(document, view: :requester_timeline)
        hash[:has_access] = has_access
        hash[:deleted] = false
        hash[:generated_at] = raw_event[:timestamp].to_s
        hash
      end
    end
  end
end
