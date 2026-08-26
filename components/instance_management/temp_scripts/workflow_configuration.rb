# frozen_string_literal: true
# def sync_configurations
#   Sharding.run_on_all_shards do
#     AccountIterator.each do |account|
#       account.make_current
#       Workflow::WfBase.where(account_id: account.id).each do |record|
# 		populate_logic(record)
# 	  end
#     end
#   end
# end

# def populate_logic(record)
#   return if record.api_name.present?
#   record.send(:set_api_name)
#   record.update_columns(api_name: record.api_name) if record.api_name.present?
#   record.safe_send(:populate_configuration)
# end

# sync_configurations
