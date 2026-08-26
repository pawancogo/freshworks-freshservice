module Asset
	module RelMapHelper

		include Asset::SanitizerHelper
		
		FETCH_SELECTED_CI_ITEMS_PARAMS_OPTIONS = %w(requesters agents departments applications).freeze
		RELATIONSHIP_DIRECTIONS = ['forward_relationship', 'backward_relationship'].freeze
		VALID_ASSOCIATIONS = {"item" => "Cmdb::ConfigItem", "department" => "Itil::Department", "requester" => "User", "agent" => "Agent", 'application' => 'Cmdb::Application'}.freeze
		VALID_RELATIONSHIP_FIELDS = %w(config_items requesters agents departments applications ci_type).freeze

		def map_view
			@map_view = {:name => escape_quotes(@item.name),:asset_id => @item.display_id, :pk_id => @item.id, :ciTypeCls => get_cmdb_cls(@item), :forward => [], :inverse => [], :type => "item", :agent_permission => current_user.has_asset_permission?(@item)}
			get_all_children true
			render :layout=>false
		end

		def quick_associate_dialog
			@all_assets = current_account.config_items.permissible(current_user).active.select("id,name").each_with_object({}) { |item, hash| hash[item.name] = item.id }
			render :partial => "add_asset_dialog"
		end

		def quick_associate
			render json: {:status => "Error"} and return if (invalid_type? params[:type]) || (params[:type] == "item" && params[:type_id].first.to_i == params[:item_id].to_i)
			@item = load_object params[:type], params[:obj_id]
			associate_relation
			get_child_relationship
		end

		def more_assets
			fetch_sub_tree_cis
			render :partial => "fullscreen_ci_data_table" 
		end

		def bulk_associate
			obj, assoc = params[:obj_type], params[:association_type]
			render json: {:status => "Error"} and return if (args_invalid? obj, assoc)
			@item = load_object params[:obj_type],params[:obj_id]
			rel_array = params[:rel_data]
			input_array = params[:assoc_data]
			rel = ::Asset::Cache::RelationshipMap.relationship_types_cache.map(&:id) & rel_array.map(&:to_i)
			id_array = input_array.flatten.select { |elem| [true, false].exclude? elem}.uniq
			objects_array = load_objects assoc,id_array
			input_array.each_with_index do |elem,index|
				next if rel.exclude? rel_array[index].to_i 
				is_fwd = elem[0]
				item_array = elem[1].map(&:to_i) & objects_array
				item_array.each do |asset_id|
					next if asset_id == @item.id && assoc == obj
					is_fwd ? @item.ci_relationships.create(:relationship_id => rel_array[index], :secondary_id => asset_id, :secondary_type => VALID_ASSOCIATIONS[assoc]) : 
					@item.reverse_ci_relationships.create(:relationship_id => rel_array[index], :primary_id => asset_id, :primary_type => VALID_ASSOCIATIONS[assoc])
				end
			end
			get_child_relationship
		end

		def get_child_relationship
			unless @item
				render json: {:status => "Error"} and return if (invalid_type? params[:obj_type])
				rel_map_item(params[:obj_id],params[:obj_type]) 
			else
				@map_view = load_item_map @item
			end
			get_all_children true
			render json: @map_view
		end

		def get_asset_details
			render json: {:status => "Error"} and return if (invalid_type? params[:obj_type])
			partial_hash = {:agent => :requester, :item => :config_item}
			type = params[:obj_type].try(:to_sym)
			@item = load_object(type, params[:obj_id])
			if type == :department
				@deparment_users = @item.users
			elsif type == :requester
				@user = @item
				@users_active_tickets = @item.tickets.visible
			elsif type == :agent
				@user = @item.user
				@users_active_tickets = current_account.tickets.assigned_to(@user).unresolved
			elsif type ==:item
				load_requests @item, true
			end
			@users_active_cis = @item.config_items.active.includes([:ci_type, :agent, :user]) if (partial_hash.rassoc :requester).include? type
			partial = partial_hash[type] || type
			render :partial => "asset_map_#{partial}_side_tab"
		end 

		def have_children
			@item = load_object params[:obj_type],params[:obj_id]
			@next_level = items_with_children construct_query
			render :json => @next_level
		end 

		def load_relationship_types
			@relationship_types = ::Asset::Cache::RelationshipMap.relationship_types_cache.each do |elem|
				elem.forward_relationship = escape_quotes elem.forward_relationship
				elem.backward_relationship = escape_quotes elem.backward_relationship
			end
		end

		private

		#Revisit map view 2.0
		def fetch_sub_tree_cis
			ci_type = params[:ci_type] ? Cmdb::CiType.find_from_cache({id: params[:ci_type]}) : (@hardware_ci_type || ((hw = current_account.ci_types.hardware).disabled ? Cmdb::CiType.find_from_cache(:all).first : hw))
			@items = ci_type.fetch_subtree_ci_items_per_page(nil,30,nil,nil)
		end

		def load_requests(item, load_agent = false)
			include_items = load_agent ? [:owner, :itil_module_status] : [:itil_module_status]
			@problems = item.problems.exclude_archived_ws.visible.includes(include_items).all
			itil_change_ids = item.asset_requests.where(requestable_type: 'Itil::Change').distinct.pluck(:requestable_id)
			@itil_changes = current_account.itil_changes.exclude_archived_ws.visible.includes(include_items).where(id: itil_change_ids) if itil_change_ids.present?
			@releases = item.releases.exclude_archived_ws.visible.includes(include_items).all
			@itil_tickets = item.tickets.exclude_archived_ws.visible.includes(load_agent ? [:ticket_status, :responder] : [:ticket_status]).all
			@itil_archive_tickets = item.archive_tickets.exclude_archived_ws.includes(load_agent ? [:ticket_status, :responder] : [:ticket_status]).all if Account.current.ticket_archival?
			@ticket_requests = item.cmdb_requests.where(requestable_type: "Catalog::RequestedItem").exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).includes({requestable: preload_sr_associations }).order(:from_date)
			@project_ids = item.cmdb_requests.where(requestable_type: "Project").pluck(:requestable_id).join(",") if current_account.features_included?(:project)
			@alerts = get_alerts_with_asset_id(item) # showing alerts for respective asset_id in associations of asset page
		end

		def get_alerts_with_asset_id(item)
			return [] unless current_account.features_included?(:alert_management)

			alerts_response = ::Ams::LinkedAlertsForAssetService.new({ asset_id: item.display_id }).call
			return [] unless alerts_response&.key?('alerts')

			alerts_response["alerts"]
		end

		def preload_sr_associations
			preload_associations = [:item, {service_request: [:ticket_status, :responder]}]
			preload_associations << {archived_service_request: [:ticket_status, :responder]} if Account.current.ticket_archival?
			preload_associations
	    end

		def construct_query hash={}
			( (params[:plotted_items] || {}).keys & VALID_ASSOCIATIONS.values ).each_with_object({}) { |elem, hash| hash[elem] = params[:plotted_items][elem].map(&:to_i) unless elem.blank? }
		end

		def invalid_type? arg
			VALID_ASSOCIATIONS.exclude? arg
		end

		def associate_relation assoc_type='item', source='item'
			response = { success: true, error_msgs: [] }
			raise("Can't create relationship to a deleted item") if (@item.is_a?(Cmdb::ConfigItem) && !@item.is_active?)
			params[:type_id].each do |id|
				begin
					associated = get_associated(id, assoc_type, source)
					raise("This #{params[:type].singularize} is deleted or invalid") if associated.nil?
					raise("Creating a relationship with self is invalid.") if (associated.eql?(@item))
					if params[:relationship_type] == "forward_relationship"
						@ci_relation = @item.ci_relationships.create!(:secondary => associated,
					                                                :relationship_id => params[:relationship_type_id])
					elsif params[:relationship_type] == "backward_relationship"
						@ci_relation = @item.reverse_ci_relationships.create!(:primary => associated,
					                                                :relationship_id => params[:relationship_type_id])
					end
				rescue Exception => e
					response[:success] = false
					response[:error_msgs] << { type_id: id, error: e.message }
				end
			end
			response
		end

		def get_associated(id, assoc_type='item', source='item')
			if assoc_type.eql?(source)
				item = current_account.config_items.active.find_by(id: id)
				current_user.has_asset_permission?(item) ? item : nil
			elsif FETCH_SELECTED_CI_ITEMS_PARAMS_OPTIONS.include? assoc_type
				module_type = RailsFullSanitizer.sanitize(params[:type])
				module_association = (Asset::RelationshipConstants::MODULES_WITH_ALT_ASSOCIATION_NAME[module_type.pluralize.to_sym] || module_type)
				current_account.safe_send("#{module_association}").find_by(id: id)
			elsif assoc_type.eql?('config_items')
				# Added for Relationships API. This is a workaround.
				current_account.config_items.active.find_by(display_id: id)
			end
		end

		def load_child_map
			load_child_attr @config_items, true if @config_items.present?
			load_child_attr @config_items_associated if @config_items_associated.present?
		end

		def rel_map_item(asset_id,asset_type)
			asset_type = asset_type.strip
			@item = load_object asset_type, asset_id
			@map_view = load_item_map @item
		end

		def load_item_map item
			hash = load_map item
			hash.merge!({:forward => [],:inverse => []})
		end

		def load_map item
			if item.is_a?(Cmdb::ConfigItem)
				ciTypeCls = get_cmdb_cls(item)
				display_id = item.display_id
				type= "item"
			elsif item.is_a?(User)
				ciTypeCls = item.deleted ? "deleted requester" : "requester"
				type= "requester"
			else
				ciTypeCls = item.class.name.demodulize.downcase
			end
			{:name => escape_quotes(item.name),:asset_id => display_id || item.id, :pk_id => item.id, :ciTypeCls => ciTypeCls, :type=> type || ciTypeCls, :agent_permission => current_user.has_asset_permission?(item)}
		end

		def load_objects type, id_array
			type = type.to_sym
			obj_hash = { department: 'departments', requester: 'users', application: 'cmdb_applications'}
			case type
			when :agent then
				current_account.agents_from_cache.map(&:id) & (id_array.map(&:to_i))
			when :item then
				current_account.config_items.active.where(id: id_array).pluck(:id)
			else
				current_account.send(obj_hash[type]).where(id: id_array).pluck(:id)
			end
		end

		def load_object type, id
			type = type.to_sym
			obj_hash = { department: 'departments', requester: 'users', application: 'cmdb_applications' }
			case type
			when :agent then
				current_account.agents_from_cache.detect {|elem| elem.id == id.to_i }
			when :item then
				current_account.config_items.find_by(display_id: id)
			else
				current_account.send(obj_hash[type]).find_by(id: id)
			end
		end

		def get_all_children child_map=false
			@config_items_associated = (@config_item || @item).reverse_ci_relationships.includes([:primary, :relationship]).all
			@config_items = (@config_item || @item).ci_relationships.includes([:secondary, :relationship]).all
			load_child_map if child_map
		end

		def load_child_attr items, is_fwd = false, hash = {}
			rel, direction, assoc = is_fwd ? ["secondary", :forward ,:forward] : ["primary", :backward, :inverse]
			items.each do |elem|
				hash[elem.relationship_id] = {:name => escape_quotes(elem.relationship.send("#{direction}_relationship") ), assoc => []} unless hash.include? elem.relationship_id
				hash[elem.relationship_id][assoc] << load_map(elem.send(rel))
			end
			@map_view[assoc] = hash.values if hash.any?
		end

		def items_with_children all_rel
			return {} unless all_rel.present?
			primary = get_grand_children all_rel, true
			secondary = get_grand_children all_rel
			fwd = process_grand_children( primary,all_rel)
			total = process_grand_children( secondary,all_rel, fwd, false)
		end

		def get_grand_children child_hash, fwd = false
			rel_type, rel_id = fwd ? [:primary_type, :primary_id] : [:secondary_type, :secondary_id]
			separator, conditions = "", "account_id = ? and "
			to_ret = [ current_account.id ]
			child_hash.each do |key, val|
				conditions << " #{separator} ( ( #{rel_id} in (?) and #{rel_type}= ? ) )"
				to_ret.push val, key
				separator = " or "
			end
			Cmdb::CiRelationship.select("primary_type, primary_id, secondary_type, secondary_id").where(to_ret.insert(0,conditions)).to_a
		end

		def process_grand_children rel_array, total_rel, inject_with = {}, fwd = true
			rev_rel_id, rev_rel_type, rel_type, rel_id = fwd ? [:secondary_id, :secondary_type, :primary_type, :primary_id] : [:primary_id, :primary_type, :secondary_type, :secondary_id]
			item_class_name, item_id = @item.class.name, @item.id
			rel_array.each_with_object(inject_with) do |elem, hash|
				skip_id,skip_type, incl_id, incl_type = elem[rev_rel_id], elem[rev_rel_type], elem[rel_id], elem[rel_type]
				next if hash[incl_type] && hash[incl_type].include?(incl_id) #if child item has already been detected to have (grand)children already
				next if (skip_id == item_id && skip_type == item_class_name)		 #if this relationship is with parent item 
				child_array = total_rel[ incl_type ]
				(hash[incl_type] ||= []) << incl_id if (child_array && child_array.include?(incl_id))
			end
		end

		def args_invalid? item, assoc
			(VALID_ASSOCIATIONS.exclude? item) || (VALID_ASSOCIATIONS.exclude? assoc) || ( item != "item" && assoc != "item" )
		end

	end
end
