# frozen_string_literal: true

module Itam
  module Services
    module Cmdb
      class BuildingsReader < BaseReader
        def initialize
          super(endpoint: :buildings_check)
        end

        def check_locations(location_ids)
          payload = { location_ids: location_ids }
          Itam::Utils::ApiClientService.new.post(payload.to_json, ENDPOINTS[:buildings_check])
        end
      end
    end
  end
end
