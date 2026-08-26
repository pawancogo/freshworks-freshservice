# frozen_string_literal: true

module TimeTracking
  module Constants
    module Base
      TTAAS_MGMT_CONFIG = YAML.load_file(Rails.root.join('config/time_tracking_service.yml'))[Rails.env].deep_symbolize_keys!

      TT_BASE_URI = '/api/_/time-tracking/channel'
    end
  end
end
