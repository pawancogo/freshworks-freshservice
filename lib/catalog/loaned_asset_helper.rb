module Catalog::LoanedAssetHelper

	def asset_scope(cond_hash = {})
 		join = "JOIN cmdb_ci_level_0_fields on cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id"
 		conditions = "(cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.asset_state_field} in (?))"
 		values = [[Cmdb::CmdbHelper::IN_USE,Cmdb::CmdbHelper::IN_STOCK]]

 		if cond_hash[:location_id].present?
 			conditions << " and (cmdb_config_items.location_id = ?)"
 			values << cond_hash[:location_id]
 		end
 		if cond_hash[:reserved_assets].present?
 			conditions << "and (cmdb_config_items.id not in (?))" 
 			values << cond_hash[:reserved_assets]
 		end
 		if cond_hash[:sSearch].present?
 			conditions << "and (cmdb_config_items.name like ? )" 
 			values << "#{cond_hash[:sSearch]}%"
 		end
 		if cond_hash[:join_locations]
 			join << " inner join cmdb_locations on cmdb_locations.id = cmdb_config_items.location_id and cmdb_locations.account_id = cmdb_config_items.account_id"
 		end

 		if cond_hash[:product_id]
 			conditions << "and (cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = #{cond_hash[:product_id]})"
 		elsif cond_hash[:ci_type_id]
 			conditions << "and (cmdb_config_items.ci_type_id = #{cond_hash[:ci_type_id]})"
 		end
 		items_obj = if User.current && User.current.agent? && !cond_hash[:skip_asset_permission_check]
 			            Account.current.config_items.permissible(User.current)
 			          else
 			            Account.current.config_items
 		end
 		items_obj.active.loaner.joins(join).where(values.unshift(conditions))
	end
	private
		def load_locations
	  		return unless feature?(:cmdb)
	  		item = @item || @requested_item.item
	  		if (@item || @requested_item).loaned?
	  			if item.ci_type_id?
	  				@locations = asset_scope(:product_id => item.product_id,:ci_type_id => item.ci_type_id,:join_locations => true).select("cmdb_locations.id,cmdb_locations.name").uniq.collect{|location| [location.name,location.id] }
	  			else
	  				@locations = current_account.cmdb_locations.select([:id,:name]).collect{|location| [location.name,location.id] }
	  			end
	  			@locations.unshift(["...",""]) if @locations.present?
			end
	  	end

	  	def load_loaner_item
	  		@item = current_account.catalog_items.active.visible.loaner.find_by_param(params[:id])
	  	end
end