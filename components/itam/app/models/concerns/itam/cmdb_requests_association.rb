# frozen_string_literal: true
module Itam
  module CmdbRequestsAssociation
    extend ActiveSupport::Concern
    included do
      has_many :device42_cmdb_requests, class_name: 'Itam::Cmdb::Request', as: :requestable, dependent: :destroy
      accepts_nested_attributes_for :device42_cmdb_requests
    end

    def cmdb_requests
      if Account.current.itam_powered_from_device42?
        device42_cmdb_requests
      else
        super
      end
    end

    # Dynamically defines helper methods to fetch associated item IDs for specific CI categories.
    # The following methods are defined:
    # - associated_d42_device_ids
    # - associated_d42_resource_ids
    # - associated_d42_asset_ids
    # - associated_d42_business_service_ids
    Itam::Constants::CI_CATEGORIES.each do |ci_category|
      define_method "associated_d42_#{ci_category}_ids" do # utilised in [components/ticket/app/models/helpdesk/ticket/itil_ticket.rb, app/models/concerns/itil/common_methods.rb]
        device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[ci_category.pluralize.to_sym], added_by: [Itam::Cmdb::Request::ADDED_BY[:user], Itam::Cmdb::Request::ADDED_BY[:alert_management]]).pluck(:item_id)
      end
    end
  end
end
