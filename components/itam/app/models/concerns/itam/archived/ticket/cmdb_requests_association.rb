# frozen_string_literal: true
module Itam
  module Archived
    module Ticket
      module CmdbRequestsAssociation
        extend ActiveSupport::Concern
        included do
          has_many :device42_cmdb_requests, -> { where(requestable_type:  ::Helpdesk::Archived::Ticket::ASSOCIATION_TYPE) }, class_name: 'Itam::Cmdb::Request', foreign_key: 'requestable_id', dependent: :destroy
          accepts_nested_attributes_for :device42_cmdb_requests
        end

        def cmdb_requests
          if Account.current.itam_powered_from_device42?
            device42_cmdb_requests
          else
            super
          end
        end
      end
    end
  end
end
