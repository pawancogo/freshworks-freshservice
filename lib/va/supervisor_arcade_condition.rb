class Va::SupervisorArcadeCondition < RuleEngine::Condition
	
	QUERY_COLUMNS = {
	    'subject_or_description'  => [ 'helpdesk_tickets.subject', 'helpdesk_tickets.description' ],
	    'from_email'              => 'users.email',
	    'contact_name'            => 'users.name',
	    'department_name' 		  => 'itil_departments.name',
	    'department_id'			  => 'helpdesk_tickets.department_id_value',
	    'st_survey_rating'        => 'helpdesk_schema_less_tickets.int_tc01',
	    'folder_id'               => 'solution_articles.folder_id',
	    'thumbs_up'               => 'solution_articles.thumbs_up',
	    'forum_id'                => 'topics.forum_id',
	    'user_votes'              => 'topics.user_votes',
	    'to_emails' => 'helpdesk_schema_less_tickets.to_emails',
	    'hours_since_custom_status' => ['helpdesk_ticket_states.status_updated_at', 'helpdesk_tickets.status'],
	    'user_job_title'		=> 'users.job_title',
	    'location'			=> 'users.location_id',
	    'departments'		=> 'department_id_value'
	  }

	  #filter_query is required for both supervisor and quest
	  def filter_query
	    handler.filter_query
	  end

	  delegate :filter_json_query, to: :handler

	  def db_column
	    return QUERY_COLUMNS[key] if QUERY_COLUMNS.key? key
	    return db_column_for_user if evaluate_on_type == :requester
	    #method_defined? doesn't work..
	    return "helpdesk_tickets.#{key}" if Helpdesk::Ticket.column_names.include? key
	    return "helpdesk_ticket_states.#{key}" if Helpdesk::TicketState.column_names.include? key
	    return "helpdesk_schema_less_tickets.#{key}" if Helpdesk::SchemaLessTicket.column_names.include? key
	    return "helpdesk_ticket_ms_values.multi_dropdown_data" if Account.current.memoized_all_ticket_multi_select_fields.map { |_key, value| value.prefered_ff_col }.include?(key)
	    return "helpdesk_ticket_additional_data.#{key}" if Helpdesk::TicketAdditionalData.column_names.include? key
	    # for non filterable text and paragraph fields
	    return "helpdesk_ticket_text_field_data.#{@field.text_para_db_column}" if (@field = Account.current.memoized_non_filterable_ticket_fields_by_name[key]).present? && @field.flexifield_def_entry_id.nil?
			return "helpdesk_ticket_additional_data.#{ticket_global_field_column(key)}" if global_field?(key)
	    #Following things will have a high penalty due to higher number of db queries.
	    #Need to optimize.
	    "flexifields.#{FlexifieldDefEntry.ticket_db_column key}"
	  end

		def db_column_for_user
			return "users.#{key}" if User.column_names.include? key
			contact_field = Account.current.contact_form.all_custom_contact_fields.detect { |cnf| cnf.name == key }
			raise NoMethodError, "The custom field '#{key}' not found in contact_form" unless contact_field
			"contact_field_data.#{contact_field.column_name}"
		end

		def ticket_global_field_column(field_name)
			global_field(field_name)&.prefered_ff_col
		end

		def global_field?(field_name)
			global_field(field_name)&.global_field?
		end

		def global_field(field_name)
			Account.current.global_workspace_from_cache.memoized_all_ticket_fields_by_name[field_name]
		end
end