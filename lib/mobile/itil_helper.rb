module Mobile::ItilHelper	
	include Asset::CiTypeToAssetType
	include ApiFormFieldMethods

	def rhs_menu				
		tabs = send("#{cname}_tab_entries_mobile")				
		result = tabs.map { |tab| 
			{
				:name => tab[1],
				:type => tab[0],
				:count => tab[2]						
			}
		}		
		respond_to do |format|		
			format.nmobile{
				render :json => { :sub_menu_items => result}
			}
		end
	end
	
	private
		# retrieve module(itil) specific filter names for mobile.
		def mobile_filter_list
			dynamic_views = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false} }
			Change::Filter.send(:default_views).concat(dynamic_views)
		end

		# retrieve form fields for itil modules
		def mobile_form_fields(filter = false, is_edit = false, translate_label = false, workspace = Account.current)
			is_edit ||=  params[:id].present?
			field_arr = fetch_fields(filter, workspace).each_with_object([]) do |field, fields|
				if(is_edit)
					next if cname == 'change' && field.content_field?
					if(Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type))
						field_value = { category_val: @item.send(field.field_name) }
						field.nested_levels.each do |ff|
							field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = @item.send(ff[:name])
						end
					elsif field.field_type.eql?("default_requester")
						field_value = @item.requester.email if @item.requester
					else
					    field_value = @item.is_a?(Itil::Change) ? @item.field_value(field.field_name) : @item.safe_send(field.field_name)
					end
				end   
				field.label = field.get_label_name(field, "change") if translate_label
				field_hash = field.as_json({:except => [:account_id]})["change_field"]
				field_hash[:agent_groups] = agent_groups_map(workspace) if field.field_type == "default_agent"
				field_hash[:nested_choices] = field.nested_choices if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
				field_hash[:nested_levels] = field.nested_levels if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
				field_hash[:field_value] = field_value  
				if field.field_type.eql?"default_agent".freeze
     				field_hash[:choices] = workspace.technicians.includes(:avatar).collect { |c| [c.name, c.id, c.avatar_url] }
   				elsif field.field_type.eql?"default_department".freeze
      				field_hash[:searchable] = department_search_enabled?
      				if field_hash[:searchable]
      					field_hash[:choices] = !@item.try(:department).try(:id).nil?? 
      					      [field.choices.detect{ |dept| dept if dept[1].to_i == @item.try(:department).try(:id) }] : []
      				else
      					field_hash[:choices] = field.choices
      				end
      	elsif field.field_type.eql?("default_group")
    			field_hash[:choices] = workspace.groups_from_cache.collect { |c| [CGI.unescapeHTML(c.name), c.id] }
				elsif field.field_type.eql?('default_workspace')
					field_hash[:workspace_choices] = fetch_workspace_choices
      			elsif field&.all_lookup_field? && field.lookup_location_field?
			        @location_tree ||= location_tree_choice(Account.current.cmdb_locations.select(:id, :name, :ancestry).arrange(order: :name))
			        field_hash[:location_tree_choiceices] = @location_tree # using location_choices key, instead of choices as location_choices -> array of objects and choices -> array of arrays.
    			else
      				field_hash[:choices] = field.choices
    			end      
				field_hash[:domtype] = field.dom_type
				field_hash[:is_default_field] = field.is_default_field?
				field_hash[:field_name] = field.field_name
				field_hash[:label] = CGI.unescapeHTML(field.label)
				fields.push(field_hash)
			end
			field_arr
		end

		def plan_form_fields(is_template = false, workspace = Account.current)
			workspace.change_planning_fields_from_cache.each_with_object([]) do |field, arr|
				arr << field_hash("html_paragraph", field.label, field.name, is_template)
			end
		end

		def fetch_attachment_json is_template, f_name, obj
			is_template ? @plan_attachments[f_name].as_json :  obj.attachments.as_json
		end

		def field_hash(dom_type, label, f_name, is_template)
			obj = @item.send("#{f_name}") if @item.present?
		        {
		                :label => label,
		                :name => f_name,
		                :required => false,
		                :field_value => obj ? obj.description_html : nil,
		                :choices => [],
		                :domtype => dom_type,
		                :attachments => obj ? fetch_attachment_json(is_template, f_name, obj) : []
		        }
		end

		def fetch_fields(filter, workspace)
			# this is used to render custom filter fields alone
			if filter
				fields = workspace.send("#{cname}_fields_from_cache").select { |field| Change::Filter::ESM_MOBILE_FILTER_OPTIONS.include?(field.field_type.to_sym) }
			else
				fields = (cname == 'change') ? workspace.change_fields_from_cache(true) : current_account.send("#{cname}_fields_from_cache")
			end
			fields.unshift(Itil::ChangeField.find_by(field_type: 'default_workspace')) if Workspace.multi_workspace_mode? && !filter
			fields
		end

		def agent_groups_map(workspace = Account.current)
			workspace.users.userid_groupid_map.each_with_object({}) do |record, hash|
				(hash[record.user_id] ||= []).push(record.group_id)
			end.each_with_object([]) do |row, array|
				array.push({
					:agent_id => row.first,
					:group_ids => row.last
				})
			end
		end

		# mobile view_tab api methods start here

		def handle_view_tab_api(mod)
			unless Mobile::Actions.const_get("#{cname.capitalize}::VIEW_TABS").include?(params[:tab_type])
				render json: { error: "Not Found" }, status: 404
			else
				@item ||= mod
				render json: send(params[:tab_type])
			end
		end

		def incidents
      (params[:archived] && params[:archived].to_bool) ? archived_incidents : active_incidents
    end

    def active_incidents
      {
	      incidents: @item.list_incidents.exclude_archived_ws.visible.includes({flexifield: :flexifield_def}, :ticket_states,
        	                                            :ticket_status, :requester, :responder).map(&:to_mob_json_index),
        incidents_caused: @item.list_incidents_caused.exclude_archived_ws.visible.includes({flexifield: :flexifield_def}, :ticket_states,
                                                                  :ticket_status, :requester, :responder).map(&:to_mob_json_index)
			}
    end

    def archived_incidents
      {
	      incidents: @item.archived_tickets.exclude_archived_ws.map do |ticket|
	        Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id, ticket)
	      end.map(&:to_mob_json_index),
	      incidents_caused: @item.archived_tickets_caused.exclude_archived_ws.map do |ticket|
	        Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id, ticket)
	      end.map(&:to_mob_json_index)
      }
    end
		
		def cis
			{
				cmdb_requests: @item.cmdb_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).includes({ item: :user}).map(&:to_mob_json)
			}
		end

		def archived_params?
			params.include?("archived") and params[:archived].eql?("true") and Account.current.ticket_archival?
		end

	def related_tickets
		if @item.minor_ticket?
				parent_ticket = archived_params? ? @item.major_archived_ticket : @item.major_ticket
			{ major_ticket: parent_ticket.present? ? parent_ticket.to_mob_json_index : nil }
		else
			if @item.major_ticket?
				child_assoc = archived_params? ? :minor_archived_tickets : :minor_tickets
				minor_tickets = @item.send(child_assoc).exclude_archived_ws.includes([:requester , :responder]).order('helpdesk_major_minor_tickets.id' => 'DESC')
			end
			{ minor_tickets: (minor_tickets&.map(&:to_mob_json_index) || []) }
		end
    end

        #Mobdule Tabs Methods 
    def ticket_tab_entries_mobile
			tabs = [
				['tasks' , t("admin.placeholders.tasks") , @item.itil_tasks.exclude_archived_ws.size]
			]
			tabs << ['ci' , t(ci_type_to_asset_type("itil.cmdb.ci")) , @item.config_items.exclude_archived_ws.size] if current_account.features_included?(:cmdb)
			tabs << ['alert' , t('alert_info.alerts') , @item.alert_count] if Ams.enabled_in_current_account? && @item.ams?

			additional_items = get_others_redis_hash((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => @item.account_id, :ticket_id => @item.id})) if @item.service_request?
			related_tickets_feature = current_account.features_included?(:related_tickets)
	    	if Itil::CommonTicketMethods.related_tickets_needed?(related_tickets_feature, additional_items.present?, @item)
	      		tabs.insert(0, ['related_tickets',(@item.minor_ticket? ? (t('itil.related_tickets.parent_ticket')) : (t('itil.related_tickets.child_tickets'))), Itil::CommonTicketMethods.related_tickets_count(additional_items, @item) ,"icon-link",view_tab_itil_ticket_path(:tab_type => 'related_tickets', :id => @item.display_id)])
		    end
		    return tabs	    
		end

		def change_tab_entries_mobile
		    [ ['notes' , t('itil.tab_section.notes') , @item.conversation_count],
		      ['tasks' , t('itil.tab_section.tasks') , @item.itil_tasks.exclude_archived_ws.size],
		      ['incidents' , t('itil.tab_section.associated_tickets') , @item.list_incidents.exclude_archived_ws.visible.size + @item.list_incidents_caused.exclude_archived_ws.count],
		      ['ci' , t(ci_type_to_asset_type('itil.tab_section.cis')) , @item.config_items.exclude_archived_ws.size]
		    ]
  		end

	def mobile_api_workspace(workspace_id)
		return Account.current.global_workspace_from_cache if workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
		workspace_id.present? ? User.current.user_workspaces(:create_changes).detect { |ws| ws.display_id == workspace_id.to_i }.make_current : Account.current
	end
end
