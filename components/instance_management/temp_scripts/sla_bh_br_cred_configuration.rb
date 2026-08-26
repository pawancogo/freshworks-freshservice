# frozen_string_literal: true
# def sync_configurations
#   Sharding.run_on_all_shards do
#     AccountIterator.each do |account|
#       account.make_current
#       account.global_workspace_from_cache.make_current
#       [
#         Itil::Credentials, Helpdesk::SlaPolicy, Helpdesk::OlaPolicy,BusinessCalendar, BusinessRule
#       ].each do |model|
#         model.all.find_each do |record|
#           populate_logic(record)
#         end
#       end

#       account.workspaces.where("display_id != #{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}").each do |workspace|
#         workspace.make_current
#         [Config, Itil::Credentials, Helpdesk::SlaPolicy, Helpdesk::OlaPolicy, BusinessCalendar, BusinessRule].each do |model|
#           model.all.find_each do |record|
#             populate_logic(record)
#           end
#         end
#       end
#     end
#   end
# end

# def populate_logic(record)
#   return if record.api_name.present?
#   record.update_columns(api_name: record.api_name_generator.call(record))
#   record.safe_send(:populate_configuration)
# end

# sync_configurations
