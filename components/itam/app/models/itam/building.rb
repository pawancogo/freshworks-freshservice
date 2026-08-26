# frozen_string_literal: true

module Itam
  class Building
    include ActiveModel::Model

    MAX_LOCATION_IDS_PER_REQUEST = 1000

    class << self
      def locations_present?(location_ids)
        return false if location_ids.blank?

        reader = Itam::Services::Cmdb::BuildingsReader.new

        location_ids.each_slice(MAX_LOCATION_IDS_PER_REQUEST) do |batch_ids|
          response = reader.check_locations(batch_ids)
          return true if response.present? && response['buildings_present'] == true
        end
        false
      rescue => e
        Rails.logger.error("Error checking buildings for locations in account #{Account.current.id}: #{e.message}")
        true
      end
    end
  end
end
