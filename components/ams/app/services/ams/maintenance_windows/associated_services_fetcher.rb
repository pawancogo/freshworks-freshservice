# frozen_string_literal: true

module Ams
  module MaintenanceWindows
    class AssociatedServicesFetcher < Ams::BaseAssociatedServicesFetcher
      def initialize(change_window:, page:, per_page:)
        @change_window = change_window
        super(page: page, per_page: per_page)
      end

      def call
        return not_found_result if change_display_id_map.empty?

        super
      end

      private

      def fetch_cmdb_requests
        return Itam::Cmdb::Request.none if change_display_id_map.empty?

        Itam::Cmdb::Request
          .where(requestable_type: 'Itil::Change', requestable_id: change_display_id_map.keys)
          .services
      end

      def build_payload(cmdb_requests, total_entries)
        Itam::Cmdb::RequestBlueprint.render_as_hash(
          cmdb_requests,
          view: :associated_services_for_window,
          root: :associated_services,
          meta: request_meta(total_entries),
          change_display_id_map: change_display_id_map
        )
      end

      # Returns a hash { itil_change_id => display_id } (memoized) passed to
      # RequestBlueprint as :change_display_id_map so :associated_services_for_window
      # can add change_display_id per row. Intentionally uses `pluck` (not a preload on
      # @change_window) so only (id, display_id) is fetched in a single query; nothing
      # else in this request path needs the full Itil::Change rows.
      def change_display_id_map
        @change_display_id_map ||= @change_window.itil_changes.pluck(:id, :display_id).to_h
      end
    end
  end
end
