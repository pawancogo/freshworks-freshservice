module TicketFieldsValidation
	private

	def mandatory_fields_validation(ticket)
		# business rules can non-mandate some fields which takes precedence over form field settings. exclude non-mandated fields.
		@ticket_fields = get_workspace_ticket_fields(ticket)
		@ticket_fields.each do |field|
			if field.is_default_field? && !field.category_field?
				return false if ticket.send(field.field_name).nil?
			else
				flag = true
				custom_field_value = get_ticket_value(ticket, field)
				if current_account.features_included?(:dynamic_sections) && field.section_field?
					field.section_fields.includes(section: [:ticket_parent_field,section_picklist_mappings: :ticket_picklist_value]).each do |section_field|
						parent_field = section_field.section.ticket_parent_field 
						all_section_field_mappings = section_field.section.section_picklist_mappings
                        all_section_field_mappings.each do |section_field_mapping| 
							parent_field_pick_child = section_field_mapping.ticket_picklist_value.value 
							is_eql = parent_field_pick_child.eql?get_ticket_value(ticket,parent_field)
						    return false  if is_eql and (custom_field_value.nil? || custom_field_value == false || (field.field_type.eql?("custom_multi_select_dropdown") && custom_field_value.blank?))
                            if field.nested_field?
                            	if is_eql
                            		flag = true
                            		break
                            	else
                            		flag = false
                            		next
                            	end
                            end
						end
						break if flag && field.nested_field?
					end
				else
					return false if custom_field_value.nil? || (field.field_type.eql?("custom_checkbox") && custom_field_value == false) || (field.field_type.eql?("custom_multi_select_dropdown") && custom_field_value.blank?)
				end
				if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) && flag
					picklist_values = get_picklist_values(field)
					picklist_value = picklist_values.detect { |picklist| picklist.value.eql?(custom_field_value)}
					return false unless picklist_value
					sub_picklist_values = picklist_value.sub_picklist_values
					next unless sub_picklist_values.present?
					field.nested_ticket_fields.sort_by { |field| field.level }.each do |nested_field|
						nested_level_value = get_ticket_value(ticket, nested_field)
						return false unless nested_level_value
						break if nested_field.level > 2
						picklist_value = sub_picklist_values.detect{ |sub_picklist| sub_picklist.value.eql?(nested_level_value)}
						return false unless picklist_value
						sub_picklist_values = picklist_value.sub_picklist_values
						break unless sub_picklist_values.present?
					end
				end
			end
		end
		true
	end

	def get_workspace_ticket_fields(ticket)
		return @workspace_fields[ticket.workspace_id] if @workspace_fields.present? && @workspace_fields[ticket.workspace_id].present?
		@workspace_fields ||= {}
		@workspace_fields[ticket.workspace_id] = select_validatable_fields(ticket)&.reject { |f| br_unmandate_list&.include?(f.field_name) }
		@workspace_fields[ticket.workspace_id]
	end

	def get_ticket_value ticket, field
		%w(default_category category_child).include?(field.field_type) ? ticket.send(field.name) : ticket.custom_field_value(field.name)
	end

	def get_picklist_values field
		field.category_field? ? current_account.category_picklist_values : field.picklist_values
	end

	def select_validatable_fields(ticket)
		value = ticket.changes.key?(:status) && ticket.status
		closed = ::Ticket::TicketField::TicketStatus::CLOSED
		resolved = ::Ticket::TicketField::TicketStatus::RESOLVED
		root_model = ticket.workspace
		if value.eql?(closed) || 
					value.eql?(resolved)
			fields = root_model.ticket_fields_and_picklist_values.mandatory_fields.visible_fields.active_ticket_fields
		else
			fields = root_model.ticket_fields_and_picklist_values.visible_fields.active_ticket_fields.where(required: true)
		end
		fields
	end

	def valid_agent_group_combination? ticket
		group = ticket.group
		return group.nil? ? true : group.agent_groups.where(observer: false).map(&:user_id).include?(ticket.responder_id)
	end

	def invalid_responder?(item, responder_id)
      return false if item.workspace.business_workspace?
      user = Account.current.users.find_by(id: responder_id)
      user.business_agent?
    end

    def workspace_privileges_violated?(item, responder_id)
      user = Account.current.users.find_by(id: responder_id)
      user.blank? || !WorkspaceStrategies::Helpers::User.fetch(:workspace_access, user, item.workspace_id)
    end
end
