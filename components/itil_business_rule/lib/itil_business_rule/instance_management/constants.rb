# frozen_string_literal: true
module ItilBusinessRule
  module InstanceManagement
    module Constants
      # If any key/value is added/updated in the LOOKUP_CLASS_MAPPER constant, update in lib/business_rules/constants.rb file as well
      LOOKUP_CLASS_MAPPER = {
        department_id: :"Itil::Department",
        department_ids: :"Itil::Department",
        responder_id: :User,
        requester_id: :User,
        reporting_manager_id: :User,
        group_id: :Group,
        group_ids: :Group,
        location: :"Cmdb::Location",
        location_id: :"Cmdb::Location",
        agent_id: :User,
        user_id: :User,
        owner_id: :User,
        requested_catalog_items: :"Catalog::Item",
        source: :"Helpdesk::TicketSource",
        status: :"Helpdesk::TicketStatus",
        role_ids: :Role,
        all_users: :"User",
        requesters: :"User",
        agents: :"User",
        departments: :"Itil::Department",
        locations: :"Cmdb::Location",
        assets: :"Cmdb::ConfigItem",
        requester_group_ids: :"Itil::RequesterGroup",
        requester_group_id: :"Itil::RequesterGroup",
        vendors: :"Itil::Vendor"
      }
    end
  end
end
