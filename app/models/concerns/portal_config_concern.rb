# frozen_string_literal: true
module PortalConfigConcern
    def self.update_portal_config(record, feature)
      return unless Account.current.mee_multiple_portals_erm?
      Account.current.portals.find_each do |portal|
        portal.update_column(:configs, portal.configs.deep_merge(feature => record.persisted?))
      end
  end
end
