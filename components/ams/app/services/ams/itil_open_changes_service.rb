# frozen_string_literal: true
module Ams
  class ItilOpenChangesService < ::ApplicationService
      include Ams::ItilChangesConcern

      attr_reader :alert_occurrence_time

      def initialize(alert_occurrence_time:, businessapp_ids: nil, device_ids: nil, resource_ids: nil, asset_ids: nil)
        @alert_occurrence_time = alert_occurrence_time
        @businessapp_ids = businessapp_ids
        @device_ids = device_ids
        @resource_ids = resource_ids
        @asset_ids = asset_ids
      end

      def call
        return [] unless @alert_occurrence_time
        cis = fetch_cis
        return [] if cis.blank?
        fetch_changes(cis)
      end

      private

      def fetch_cis
        {
          Itam::Cmdb::Request::ITEM_TYPE[:assets] => @asset_ids,
          Itam::Cmdb::Request::ITEM_TYPE[:devices] => @device_ids,
          Itam::Cmdb::Request::ITEM_TYPE[:resources] => @resource_ids,
          Itam::Cmdb::Request::ITEM_TYPE[:business_services] => @businessapp_ids
        }.compact_blank
      end

      def fetch_changes(cis)
        cis.flat_map { |item_type_id, item_ids| filter_changes(item_type_id, item_ids) }.uniq
      end

      def filter_changes(item_type_id, item_ids)
        changes = associated_changes(item_type_id, item_ids)
        changes.select! do |itil_change|
          change_window_valid?(itil_change)
        end
        changes
      end

      def associated_changes(item_type_id, item_ids) # Changes fetched only for alert CI for R1 scope
        requests = Account.current.cmdb_requests.where(requestable_type: 'Itil::Change', item_id: item_ids, item_type: item_type_id).includes(:requestable) # eager loading here
        requests.filter_map(&:requestable)
      end
  end
end
