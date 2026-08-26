class FieldFinder::CustomFinder::Ticket < FieldFinder


   	def find
	   	result = default_value_required?
		ticket_field = fetch_ticket_field(field_id) unless (parent_id || parent_name)
	    result.concat(fetch_results(ticket_field)) 
	   	super(result)
   	end

 	private

	   	def fetch_results(ticket_field)
	   		field_type = ticket_field.field_type.to_sym if ticket_field
	    	if field_type == :custom_dropdown || field_type == :custom_multi_select_dropdown
				fetch_custom_drop_down_values ticket_field
			elsif field_type == :nested_field
				fetch_first_level_values ticket_field
			else
				self.level ||= fetch_nested_field_level(field_id) 
				self.parent_id ||= fetch_parent_id(level,parent_name,parent_field_id) 
				fetch_nested_level_values(parent_id)
			end
	   	end

		def fetch_ticket_field(field_id)
			Account.current.ticket_fields_from_cache.detect{|field| field.id == field_id}
	    end


	    def fetch_parent_id(level,parent_name,field_id)
	        return Helpdesk::PicklistValue.where(" helpdesk_picklist_values.account_id = ? AND helpdesk_picklist_values.pickable_type = 'Helpdesk::TicketField' 
	       	AND helpdesk_picklist_values.pickable_id = ? AND helpdesk_picklist_values.value = ? ",Account.current.id,field_id,parent_name).pluck(:id).first if level == 2
	       	Helpdesk::PicklistValue.where(" helpdesk_picklist_values.account_id = ? 
	       			AND	 helpdesk_picklist_values.pickable_type = 'Helpdesk::TicketField' 
	            	AND helpdesk_picklist_values.pickable_id = ? AND hpv1.value = ? ",Account.current.id,field_id,parent_name)
	       	.joins("LEFT OUTER JOIN  helpdesk_picklist_values hpv1 on hpv1.pickable_id=helpdesk_picklist_values.id 
					AND hpv1.account_id=helpdesk_picklist_values.account_id AND hpv1.pickable_type = 'Helpdesk::PicklistValue'").pluck("hpv1.id").first 
	    end

		def fetch_nested_field_level(field_id)
			Account.current.nested_ticket_fields.find(field_id).level
		end

		def fetch_custom_drop_down_values(ticket_field)
			paginate_items(ticket_field.picklist_values.where(query_condition))
			.collect { |c| { picklist_id: c.id, name: CGI.unescapeHTML(CustomTranslate.label(c.value)), id: c.value, display_id: c.display_id } } unless ticket_field.nil?
		end

		def fetch_first_level_values(ticket_field)
			paginate_items(Helpdesk::PicklistValue.where(query_condition)
			.where(" account_id = ? AND pickable_id = ? AND pickable_type = 'Helpdesk::TicketField'", Account.current.id, ticket_field.id).select("id, value, display_id").order(:position))
			.collect { |c| { picklist_id: c.id, name: CGI.unescapeHTML(CustomTranslate.label(c.value)), id: c.value, display_id: c.display_id } }
		end


		def fetch_nested_level_values(parent_id)
			paginate_items(Helpdesk::PicklistValue.where(query_condition)
			.where("  account_id = ? and pickable_id=? AND pickable_type = 'Helpdesk::PicklistValue'", Account.current.id, parent_id)
			.select(" id, value, display_id").order(:position)).collect { |c| { picklist_id: c.id, name: CGI.unescapeHTML(CustomTranslate.label(c.value)), id: c.value, display_id: c.display_id } }
		end

end