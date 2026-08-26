class Cmdb::UpdateProductAssets < BaseWorker
	
	sidekiq_options :queue => :update_product_assets

	def perform(args)
		@account = Account.current
		update_cis(args[:product_id], args[:ci_type_id])
	rescue => e
    NewRelic::Agent.notice_error(e)	
	end

	def update_cis(product_id, ci_type_id)
	    @account.config_items.where(ActiveRecord::Base.send(:sanitize_sql_array,[" cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ?",product_id]))
	    	.joins("INNER JOIN cmdb_ci_level_0_fields on cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id and cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id ")
	    	.readonly(false).find_each() do |item|
	    		item.update(ci_type_id: ci_type_id)
	    end
    end

end
