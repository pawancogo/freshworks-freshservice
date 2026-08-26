# def sync_configurations
#   Sharding.run_on_all_shards do
#     AccountIterator.each do |account|
#       account.make_current
#       [
#         Agent, User, Itil::Department, Role, Cmdb::Location,
#         Itil::RequesterGroup, BusinessCalendar, ContactFieldChoice,
#         Group, WorkspacePrivilege, Workspace, Helpdesk::TicketField,
#         Helpdesk::Section, Helpdesk::PicklistValue, Helpdesk::TicketStatus,
#         Helpdesk::TicketSource, Helpdesk::NestedTicketField,
#         Itil::SharedPicklistValue, Itil::CustomFormField, Itil::PicklistValue,
#         Itil::Status, Itil::NestedField, Cmdb::RelationshipType
#         Cmdb::Finance::Depreciation, Itil::Vendor, Cmdb::CiType,
#         Cmdb::CiTypeField, Cmdb::NestedField, Cmdb::CiTypeFieldValues
#         Helpdesk::SlaPolicy,
#         # Helpdesk::OlaPolicy,
#         # BusinessRule,
#         # Itil::Credentials
#         #  Cmdb::CiTypeFieldValues,
#         # Itil::Product, Cmdb::ConfigItem,
#         # Itil::Cab
#         StateMachine::StateFlow
#       ].each do |model|
#         model.all.find_each do |record|
#           next if record.api_name.present?
#           record.send(:set_api_name)
#           record.update_columns(api_name: record.api_name) if record.api_name.present?
#         end
#       end
#     end
#   end
# end

# sync_configurations
