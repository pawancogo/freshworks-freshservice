module Itil::PlaceHoldersHelper
	include MspContentChange

  HTML_PLACEHOLDERS = Set.new(%w[approval.comments ticket.request_summary]).freeze

	RESTRICTED_PLACEHOLDER_MODULES_AND_SUBMODULES_MAPPING = {
		ticket: %w[requester actual_requester],
		problem: %w[requester],
		change: %w[requester],
		release: %w[requester],
		asset: %w[requester],
		applicationuser: %w[user],
	}

	def associated_placeholders(module_type)
  	association_map = {:ticket => ["itil_ticket_placeholders"],
  		:problem => ["itil_ticket_placeholders"],
  		:change => ["problem_placeholders"],
  		:release => ["change_placeholders"] }
  	association_map[module_type.to_sym]
  end

	def construct_category_field_placeholders(mod, association_name = nil)
		association_name = association_name || mod
	 	c_field = Workspace.current.safe_send("#{mod}_fields_from_cache").detect { |field| field.field_type.eql?('default_category') }
	 	n_fields = mod == :ticket ? :nested_ticket_fields : :nested_fields
      	nested_vals = []
      	c_field.send(n_fields).each { |nested_field|
        	name = nested_field.name
        	nested_vals << ["{{#{association_name}.#{name}_def}}", "#{I18n.t("#{mod}_fields.fields.#{name}")}" , "#{mod.capitalize} #{nested_field.label}.", "#{mod}_#{name}", { field_type: 'text' }]
      	}

      	name = c_field.name
      	placeholders = ["{{#{association_name}.#{name}_def}}", "#{I18n.t("#{mod}_fields.fields.#{name}")}", I18n.t('itil.email_notifications.placeholders.category', module: I18n.t("ticket.#{mod}").capitalize), "#{mod}_#{name}", { nested: nested_vals, field_type: 'text' }]
	    placeholders
	end

	def itil_associated_incidents_placeholders
		[
			['{{incident.urgency}}',      "#{I18n.t('ticket_fields.fields.associated_urgency')}",        I18n.t('itil.email_notifications.placeholders.urgency', :module => I18n.t('itil.incidents')),         'incident_urgency'],
			['{{incident.impact}}',      "#{I18n.t('ticket_fields.fields.associated_impact')}",        I18n.t('itil.email_notifications.placeholders.impact', :module => I18n.t('itil.incidents')),         'incident_impact']
		]
	end

  def itil_ticket_placeholders(hr_data_management_supported = false)
  	# used in itil va, observer rule_form only
	additional_information_group = Account.current.user_additional_info_field_group
    placeholders = ticket_placeholders(true, hr_data_management_supported).tap do |place_holder_hash|
    	place_holder_hash[:problem_fields] = [
  	  	['{{ticket.problem.workaround}}',I18n.t('admin.placeholders.problem_workaround', :module => I18n.t('ticket.problem')) ,I18n.t('admin.placeholders.problem_workaround', :module => I18n.t('ticket.problems')),  'problem_workaround'],
        ['{{ticket.problem.solution}}',I18n.t('admin.placeholders.problem_solution', :module => I18n.t('ticket.problem')) , I18n.t('admin.placeholders.problem_solution', :module => I18n.t('ticket.problems')),  'problem_solution'],
      	['{{ticket.problem.last_note}}',I18n.t('admin.placeholders.problem_lastnote', :module => I18n.t('ticket.problem')) , I18n.t('admin.placeholders.problem_lastnote', :module => I18n.t('ticket.problems')),  '	']
      ] if current_account.features_included?(:itil_modules)
      place_holder_hash[:system_fields] = [['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']]
    end

	  placeholders[:tickets].push(['{{ticket.id_numeric}}', I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), 'id_numeric', { field_type: 'number' }])
    placeholders[:tickets].push(add_placeholders_details('ticket.department_head', 'itil.departments.department_head',  'department_head_name'))
    nested_vals = [['{{ticket.created_at_iso}}', I18n.t('itil.change.filers.sort_fields.created_at_iso'), "", 'created_at_iso', { field_type: 'date_time' }]]
    placeholders[:ticket_fields].push(['{{ticket.created_at}}', I18n.t('itil.change.filers.sort_fields.date_created'), get_field_placeholder('', true), 'created_at', {nested: nested_vals, field_type: 'date_time'}])
		requester_key = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('requester_name_key')
		requester_placeholders = placeholders[requester_key.to_sym]
	if hr_data_management_supported
		requester_placeholders[additional_information_group.id.to_s][:placeholders].push(add_placeholders_details("ticket.#{requester_key}.reporting_manager", 'user.reporting_manager',  'reporting_manager'))
	else
		requester_placeholders.push(add_placeholders_details("ticket.#{requester_key}.reporting_manager", 'user.reporting_manager', 'reporting_manager'))
	end
	placeholders[:tickets] += WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('asset_placeholders', 'ticket')
	if placeholders.include?(:requested_for)
		if hr_data_management_supported
			placeholders[:requested_for][additional_information_group.id.to_s][:placeholders].push(add_placeholders_details('ticket.actual_requester.reporting_manager', 'user.reporting_manager',  'reporting_manager'))
		else
			placeholders[:requested_for].push(add_placeholders_details('ticket.actual_requester.reporting_manager', 'user.reporting_manager',  'reporting_manager'))
		end
	end
    placeholders[:tickets].push(['{{ticket.total_billable_hrs}}', I18n.t('admin.placeholders.billable_hrs'), "", 'total_billable_hrs', { field_type: 'number' }])
    placeholders[:tickets].push(['{{ticket.total_non_billable_hrs}}', I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs', { field_type: 'number' }])
    placeholders[:tickets].push(['{{include_attachments}}', I18n.t("dispatch.include_attachments"), I18n.t("dispatch.include_attachments_title"), 'include_attachments', { field_type: 'text' }])
    placeholders[:tickets].push(['{{ticket.acknowledged_by.name}}', I18n.t('admin.placeholders.acknowledged_by_name'), '', 'acknowledged_by_name', { field_type: 'text' }]) if Account.current.oncall_scheduling_enabled?

    add_requester_placeholders(placeholders, :ticket, hr_data_management_supported)
	add_ids_placeholder(:tickets, 'ticket', placeholders, hr_data_management_supported)
	add_system_date_iso_placeholder(placeholders)
	placeholders.merge!(onboarding_placeholders)
	placeholders.merge!(offboarding_placeholders)
	placeholders
  end

  def pcr_placeholders(association_name, mod_name, basic_info = false, additional_info = false)
	placeholders = []
	if basic_info
		placeholders << ["{{#{association_name}.requester.name}}", I18n.t('requester_name'), I18n.t('itil.email_notifications.placeholders.name_of_requester', module: mod_name), "#{association_name}_requester_name"]
		placeholders << ["{{#{association_name}.requester.email}}", I18n.t('requester_email'), I18n.t('itil.email_notifications.placeholders.requester_email'), "#{association_name}_requester_email"]
	end
	placeholders << ["{{#{association_name}.requester.location_name}}",    I18n.t('itil.email_notifications.placeholders.requester_location_name'), I18n.t('itil.email_notifications.placeholders.requester_location_name'), "#{association_name}_requester_location_name"] if additional_info
	placeholders
  end

	def problem_placeholders
		mod_name = I18n.t('ticket.problem').freeze
		hr_data_management_supported = Account.current.old_sandbox? ? false : true
		if hr_data_management_supported
			basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
		end
		place_holders = {
			
	      :problems => [
	      	           ['{{problem.id}}',           I18n.t('problem_fields.fields.problem_id') ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => mod_name),        'problem_id'],
	                   ['{{problem.subject}}',          I18n.t('problem_fields.fields.subject'),          I18n.t('itil.email_notifications.placeholders.subject', :module => mod_name),        'problem_subject'],
	                   ['{{problem.description}}',      I18n.t('problem_fields.fields.description'),        I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'problem_description'],
	                   ['{{problem.url}}',          I18n.t("itil.problem.problem_url"),            I18n.t('itil.email_notifications.placeholders.url_path', module: mod_name),         'problem_url'],
	                   add_workspace_placeholder('problem')
	                   ],
	      :problem_fields => [
	      	           ['{{problem.status}}',         I18n.t('problem_fields.fields.status'),          I18n.t('itil.email_notifications.placeholders.status', :module => mod_name),         'problem_status'],
				       ['{{problem.impact}}',         I18n.t('problem_fields.fields.impact') ,          I18n.t('itil.email_notifications.placeholders.impact', :module => mod_name),         'problem_impact'],
				       ['{{problem.priority}}',         I18n.t('problem_fields.fields.priority'),         I18n.t('itil.email_notifications.placeholders.priority', :module => mod_name),        'problem_priority'],
				       ['{{problem.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => mod_name),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.problems')),        'problem_agent_name'],
				       ['{{problem.department}}', msp_content_change('itil.problem.placeholder.problem_department'),   msp_content_change('itil.problem.placeholder.problem_department_title'), 'problem_department_name'],
				       ['{{problem.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), 'problem_group']
				       ],
		  requester:
		  	if hr_data_management_supported
				{
					basic_information_group.id.to_s => {
					name: basic_information_group.name,
					label: basic_information_group.label,
					visibility: basic_information_group.visibility,
					placeholders: pcr_placeholders('problem', mod_name, true, false)
					},
					additional_information_group.id.to_s => {
					name: additional_information_group.name,
					label: additional_information_group.label,
					visibility: additional_information_group.visibility,
					placeholders: pcr_placeholders('problem', mod_name, false, true)
					}
				}
			else
				pcr_placeholders('problem', mod_name, true, true)
					end,
		  :helpdesk => [		       	      
				       ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
				       ]
	}
		place_holders[:problem_fields] << construct_category_field_placeholders(:problem) if current_account.features_included?(:default_category)
		Workspace.current.problem_fields_from_cache.select { |field| !field.is_default_field? }.each do |custom_field|
      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      nested_vals = custom_date_field?(custom_field) ? [["{{problem.#{name}_iso}}", "#{custom_field.translated_label} iso", "#{custom_field.label} iso (Custom Field)", "problem#{name}_iso"]] : []
      place_holders[:problem_fields] << ["{{problem.#{name}}}", custom_field.translated_label, get_field_placeholder("#{custom_field.label} (Custom Field)", custom_date_field?(custom_field)), "problem_#{name}", {nested: nested_vals}]
    end
		associated_asset_placeholders("problem", place_holders[:problems])
		place_holders[:problems] << ['{{problem.total_billable_hrs}}', I18n.t('admin.placeholders.billable_hrs'), "", 'total_billable_hrs']
		place_holders[:problems] << ['{{problem.total_non_billable_hrs}}', I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs']
		place_holders[:problems] << ['{{problem.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'problem_task_dependency_status']

		add_ids_placeholder(:problems, 'problem', place_holders, hr_data_management_supported)
		nested_vals = [['{{problem.dueby_iso}}', I18n.t("itil.problem.fields.due_by_iso"), I18n.t('itil.email_notifications.placeholders.due_by_iso', module: mod_name), 'problem_due_by_time_iso']]
    place_holders[:problem_fields].insert(4, ['{{problem.dueby}}', I18n.t("itil.problem.fields.due_by"), get_field_placeholder(I18n.t('itil.email_notifications.placeholders.due_by', module: mod_name), true), 'problem_due_by_time', {nested: nested_vals}])
		if Account.current.workload_management_enabled?
			planned_nested_vals = [[['{{problem.planned_start_date_iso}}', "#{I18n.t('itil.problem.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_start_date', module: mod_name)}_iso", 'planned_start_date_iso']], [['{{problem.planned_end_date_iso}}', "#{I18n.t('itil.problem.fields.planned_end_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_end_date', module: mod_name)}_iso", 'planned_end_date_iso']]]
			place_holders[:problem_fields].insert(5, ['{{problem.planned_start_date}}', I18n.t('itil.problem.fields.planned_start_date'), get_field_placeholder(I18n.t('itil.email_notifications.placeholders.planned_start_date', module: mod_name), true), 'planned_start_date', { nested: planned_nested_vals[0] }])
	    place_holders[:problem_fields].insert(6, ['{{problem.planned_end_date}}', I18n.t('itil.problem.fields.planned_end_date'), get_field_placeholder(I18n.t('itil.email_notifications.placeholders.planned_end_date', module: mod_name), true), 'planned_end_date', { nested: planned_nested_vals[1] }])
			place_holders[:problem_fields].insert(7, ['{{problem.planned_effort}}', I18n.t('itil.problem.fields.planned_effort'), I18n.t('itil.email_notifications.placeholders.planned_effort', module: mod_name), 'planned_effort'])
		end
		add_account_url_placeholder(place_holders)
		place_holders[:problems].reject!(&:blank?)
		place_holders
	end

	def change_placeholders
		mod_name = I18n.t('ticket.change').freeze
		renamed_change_fields = Itil::ChangeField.change_fields_custom_labels
		customizable_label = Account.current.change_fields_rename?
		hr_data_management_supported = Account.current.old_sandbox? ? false : true
		if hr_data_management_supported
			basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
		end
		place_holders = {
	      :changes =>[ 
	      	         ['{{change.id}}',           I18n.t('change_fields.fields.change_id') ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => mod_name),        'change_id'],
				     ['{{change.subject}}',          I18n.t('change_fields.fields.subject'),          I18n.t('itil.email_notifications.placeholders.subject', :module => mod_name),        'change_subject'],
				     ['{{change.description}}',      I18n.t('change_fields.fields.description'),        I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'change_description'],
				     ['{{change.url}}',           I18n.t('itil.email_notifications.placeholders.url', :module => mod_name) ,             I18n.t('itil.email_notifications.placeholders.url_path', :module => mod_name),         'change_url'],
				     ['{{approval.comments}}', I18n.t('itil.email_notifications.placeholders.approval_comments'), I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments'],
				     ['{{approval.last_approver_name}}', I18n.t('itil.email_notifications.placeholders.last_approver_name'), I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name', {nested: add_placeholders_details('approval.last_approver', 'itil.email_notifications.placeholders.last_approver', 'last_approver', true)}],
				     add_placeholders_details('change.department_head', 'itil.departments.department_head',  'department_head'),
				     add_workspace_placeholder('change')
				     ],
	      :change_fields => [
				     ['{{change.status}}',         renamed_change_fields[:status], renamed_field_placeholder(:status),         'change_status'],
				     ['{{change.impact}}',         renamed_change_fields[:impact], renamed_field_placeholder(:impact),         'change_impact'],
				     ['{{change.priority}}',       renamed_change_fields[:priority], renamed_field_placeholder(:priority),        'change_priority'],
				     ['{{change.risk}}',      renamed_field_placeholder(:risk), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:risk]}",          'change_risk'],
				     ['{{change.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "Change"),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "#{mod_name}'s"),        'change_agent_name'],
				     ['{{change.type}}',      customizable_label ? renamed_field_placeholder(:change_type) : I18n.t('itil.email_notifications.placeholders.type', module: mod_name), customizable_label ? "#{I18n.t('ticket.changes')} #{renamed_change_fields[:change_type]}" : I18n.t('itil.email_notifications.placeholders.type', module: "#{mod_name}'s"),          'change_type'],
					 ['{{change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
					 ['{{change.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name', module: mod_name), I18n.t('itil.email_notifications.placeholders.group_name', module: mod_name), 'change_group']
				     ],
				:planning_details => Itil::ChangeConstants.planning_details,
		  requester:
		  	if hr_data_management_supported
				{
					basic_information_group.id.to_s => {
					name: basic_information_group.name,
					label: basic_information_group.label,
					visibility: basic_information_group.visibility,
					placeholders: pcr_placeholders('change', mod_name, true, false)
					},
					additional_information_group.id.to_s => {
					name: additional_information_group.name,
					label: additional_information_group.label,
					visibility: additional_information_group.visibility,
					placeholders: pcr_placeholders('change', mod_name, false, true) << add_placeholders_details('change.requester.reporting_manager', 'user.reporting_manager',  'reporting_manger')
					}
				}
			else
				placeholders = pcr_placeholders('change', mod_name, true, true)
				placeholders << add_placeholders_details('change.requester.reporting_manager', 'user.reporting_manager',  'reporting_manger')
					end,
	      :helpdesk => [
	                 ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
	                 ],
	      :system_fields => [
        			['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
      				]
	    }
	    place_holders[:change_fields] << construct_category_field_placeholders(:change) if current_account.features_included?(:default_category)
	    Workspace.current.change_fields_from_cache.select { |field| !field.is_default_field? }.each do |custom_field|
	      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
	      nested_vals = []
	      if custom_field.all_lookup_field?
	      	nested_vals << ["{{change.#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: custom_field.translated_label), custom_field.label, "change_#{custom_field.id}", { field_type: 'text' }]
	      	nested_vals << ["{{change.#{name}_email}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: custom_field.translated_label), custom_field.label, "change_#{custom_field.id}", { field_type: 'text' }] if custom_field.user_lookup_field?
	      end
	      nested_vals << ["{{change.#{name}_iso}}", "#{custom_field.translated_label} ISO", "#{custom_field.label} ISO (Custom Field)", "change_#{name}_iso"] if custom_date_field?(custom_field)
	      place_holders[:change_fields] << ["{{change.#{name}}}", custom_field.translated_label, get_field_placeholder("#{custom_field.label} (Custom Field)", custom_date_field?(custom_field)), "change_#{name}", {nested: nested_vals}] unless name == "type"
	    end
		associated_asset_placeholders("change", place_holders[:changes])
		associated_impacted_services_placeholders(place_holders[:changes])
		place_holders[:changes] << ['{{change.total_billable_hrs}}', I18n.t('admin.placeholders.billable_hrs'), "", 'total_billable_hrs']
		place_holders[:changes] << ['{{change.total_non_billable_hrs}}', I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs']
		place_holders[:changes] << ['{{change.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'change_task_dependency_status']

		add_requester_placeholders(place_holders, :change, hr_data_management_supported)
		add_ids_placeholder(:changes, 'change', place_holders, hr_data_management_supported)
		nested_vals = [[['{{change.planned_start_date_iso}}', "#{renamed_change_fields[:planned_start_date]} ISO", "#{renamed_field_placeholder(:planned_start_date)}_iso", 'planned_start_date_iso']], [['{{change.planned_end_date_iso}}', "#{renamed_change_fields[:planned_end_date]} ISO", "#{renamed_field_placeholder(:planned_end_date)}_iso", 'planned_end_date_iso']], [['{{change.created_at_iso}}', I18n.t('itil.change.filers.sort_fields.created_at_iso'), "", 'created_at_iso']]]
		place_holders[:change_fields].insert(4, ['{{change.planned_start_date}}', renamed_change_fields[:planned_start_date], get_field_placeholder(renamed_field_placeholder(:planned_start_date), true), 'planned_start_date', {nested: nested_vals[0]}])
    place_holders[:change_fields].insert(5, ['{{change.planned_end_date}}', renamed_change_fields[:planned_end_date], get_field_placeholder(renamed_field_placeholder(:planned_end_date), true), 'planned_end_date', {nested: nested_vals[1]}])
    place_holders[:change_fields].insert(10, ['{{change.created_at}}', I18n.t('itil.change.filers.sort_fields.date_created'), get_field_placeholder('', true), 'created_at', {nested: nested_vals[2]}])
		place_holders[:change_fields].insert(6, ['{{change.planned_effort}}', I18n.t('change_fields.fields.planned_effort'), I18n.t('itil.email_notifications.placeholders.planned_effort', module: mod_name), 'planned_effort' ]) if Account.current.workload_management_enabled?
		add_system_date_iso_placeholder(place_holders)
		place_holders[:changes].reject!(&:blank?)
		add_account_url_placeholder(place_holders)
		place_holders
	end

	def cab_agenda_place_holders
		mod_name = I18n.t('ticket.cab_meetings').freeze
		{
			cab_meeting: [
				['{{cab_meeting.name}}',        I18n.t('cab_meeting.name') ,          I18n.t('itil.email_notifications.placeholders.name', :module => mod_name),         'cab_meeting_name'],
				['{{cab_meeting.description}}',        I18n.t('cab_meeting.description') ,          I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'cab_meeting_description'],
				['{{cab_meeting.start_time}}',        I18n.t('cab_meeting.start_time') ,          I18n.t('itil.email_notifications.placeholders.start_time', :module => mod_name),         'cab_meeting_start_time'],
				['{{cab_meeting.end_time}}',        I18n.t('cab_meeting.end_time') ,          I18n.t('itil.email_notifications.placeholders.end_time', :module => mod_name),         'cab_meeting_end_time'],
				['{{cab_meeting.change_list}}',        I18n.t('cab_meeting.change_list') ,          I18n.t('itil.email_notifications.placeholders.change_list'),         'cab_agenda_list']
			]
		}
	end

	def parent_child_ticket_requester_placeholders(basic_info = false, additional_info = false)
		placeholders = []
		if basic_info
			placeholders << ['{{ticket.parent_ticket.requester.name}}', I18n.t("contact_name"), '', 'ticket_requester_name']
			placeholders << ['{{ticket.parent_ticket.requester.firstname}}', I18n.t("requester_first_name"), '', 'ticket_requester_firstname']
			placeholders << ['{{ticket.parent_ticket.requester.lastname}}', I18n.t("requester_last_name"), '', 'ticket_requester_lastname']
			placeholders << ['{{ticket.parent_ticket.from_email}}', I18n.t("custom_reports.ticket.field.req_email"), "", 'ticket_requester_email']
			placeholders << ['{{ticket.parent_ticket.requester.phone}}', I18n.t("requester_phone_no"), "", 'ticket_requester_phone']
		end

		if additional_info
			placeholders << ['{{ticket.parent_ticket.requester.address}}', I18n.t("requester_address"),   "", 'ticket_requester_address']
			placeholders << add_placeholders_details('ticket.parent_ticket.requester.reporting_manager', 'user.reporting_manager',  'reporting_manger')
		end
		placeholders
	end

	def parent_child_ticket_placeholders
		if !Account.current.old_sandbox?
			basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
		end
	  place_holders = {
      tickets: [
        ['{{ticket.parent_ticket.id}}', I18n.t("custom_reports.ticket.field.display_id"), '', 'ticket_id'],
        ['{{ticket.parent_ticket.subject}}', I18n.t("custom_reports.ticket.field.subject"), '', 'ticket_subject'],
        ['{{ticket.parent_ticket.description}}', I18n.t("custom_reports.ticket.field.description"), '', 'ticket_description'],
        ['{{ticket.parent_ticket.url}}', I18n.t('dispatch.ticket_url'), I18n.t('dispatch.ticket_url_note'), 'ticket_url'],
        ['{{ticket.parent_ticket.public_url}}', I18n.t('dispatch.ticket_public_url'), I18n.t('dispatch.ticket_public_url_note'), 'ticket_public_url'],
        ['{{ticket.parent_ticket.portal_url}}', I18n.t('dispatch.ticket_portal_url'),  I18n.t('dispatch.ticket_portal_url_note'), 'ticket_portal_url'],
        ['{{ticket.parent_ticket.tags}}', I18n.t('dispatch.tags'), '', 'ticket_tags'],
        ['{{ticket.parent_ticket.latest_public_comment}}', I18n.t('dispatch.last_public_comment'), '', 'ticket_latest_public_comment'],
        ['{{ticket.parent_ticket.group.name}}', I18n.t('dispatch.group_name'), '', 'ticket_group_name'],
        ['{{ticket.parent_ticket.agent.name}}', I18n.t('dispatch.agent_name'), '', 'ticket_agent_name'],
        ['{{ticket.parent_ticket.agent.email}}', I18n.t('dispatch.agent_email'), "", 'ticket_agent_email'],
        ['{{ticket.parent_ticket.department}}', msp_content_change('dispatch.ticket_department'), '', 'ticket_department_name'],
        ['{{ticket.parent_ticket.approval.comments}}', I18n.t('itil.email_notifications.placeholders.approval_comments'), I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments'],
        ['{{ticket.parent_ticket.approval.last_approver_name}}', I18n.t('itil.email_notifications.placeholders.last_approver_name'), I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name', {nested: add_placeholders_details('ticket.parent_ticket.approval.last_approver', 'itil.email_notifications.placeholders.last_approver', 'last_approver', true)}],
        add_placeholders_details('ticket.parent_ticket.department_head', 'itil.departments.department_head',  'department_head'),
        add_workspace_placeholder('ticket.parent_ticket')
      ],
      ticket_fields: [
        ['{{ticket.parent_ticket.status}}', I18n.t("custom_reports.ticket.field.status") , '', 'ticket_status'],
        ['{{ticket.parent_ticket.priority}}', I18n.t("custom_reports.ticket.field.priority"), '', 'ticket_priority'],
        ['{{ticket.parent_ticket.source}}', I18n.t("custom_reports.ticket.field.source"), I18n.t('dispatch.ticket_source_note'), 'ticket_source'],
        ['{{ticket.parent_ticket.ticket_type}}', I18n.t("custom_reports.ticket.field.ticket_type"), '', 'ticket_type']
      ],
      requester:
		if !Account.current.old_sandbox?
			{
				basic_information_group.id.to_s => {
				name: basic_information_group.name,
				label: basic_information_group.label,
				visibility: basic_information_group.visibility,
				placeholders: parent_child_ticket_requester_placeholders(true, false)
				},
				additional_information_group.id.to_s => {
				name: additional_information_group.name,
				label: additional_information_group.label,
				visibility: additional_information_group.visibility,
				placeholders: parent_child_ticket_requester_placeholders(false, true)
				}
			}
		else
			parent_child_ticket_requester_placeholders(true, true)
		end,
      helpdesk: [
      ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']
      ],
      system_fields: [
        ['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
        ]
    }
    @all_ticket_custom_fields ||= Workspace.current.all_ticket_custom_fields(exclude_archived: true)
    @all_ticket_custom_fields.each do |custom_field|
			next if !custom_field.is_a?(Helpdesk::TicketField)
			nested_vals = []
			if custom_field.nested_field?
				custom_field.nested_ticket_fields.each do |nested_field|
					name = nested_field.name[0..nested_field.name.rindex('_') - 1]
					nested_vals << ["{{ticket.parent_ticket.#{name}}}", nested_field.label, "", "ticket_#{name}"]
				end
			end

      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      nested_vals = [["{{ticket.parent_ticket.#{name}_iso}}", "#{custom_field.label} ISO", "#{custom_field.label} ISO", "ticket_#{name}_iso", { nested: [] }]] if custom_date_field?(custom_field)
			if custom_field.all_lookup_field?
				nested_vals << ["{{ticket.parent_ticket.#{name}_email}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: custom_field.label), custom_field.label, "ticket_#{custom_field.id}", { field_type: 'text' }] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(custom_field.data_source)
				nested_vals << ["{{ticket.parent_ticket.#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: custom_field.label), custom_field.label, "ticket_#{custom_field.id}", { field_type: 'text' }]
			end
			place_holders[:ticket_fields] << ["{{ticket.parent_ticket.#{name}}}", custom_field.label, get_field_placeholder(custom_field.label, custom_date_time_field?(custom_field)), "ticket_#{name}", { nested: nested_vals }]
    end

    nested_vals = [[['{{ticket.parent_ticket.due_by_time_iso}}', I18n.t("custom_reports.ticket.field.due_by_time_iso"), '', 'ticket_due_by_time_iso']], [['{{ticket.parent_ticket.created_at_iso}}', I18n.t('itil.change.filers.sort_fields.created_at_iso'), "", 'created_at_iso']]]
    place_holders[:tickets].insert(6, ['{{ticket.parent_ticket.due_by_time}}', I18n.t("custom_reports.ticket.field.due_by_time"), get_field_placeholder('', true), 'ticket_due_by_time', {nested: nested_vals[0]}])
    place_holders[:ticket_fields].insert(4, ['{{ticket.parent_ticket.created_at}}', I18n.t('itil.change.filers.sort_fields.date_created'), get_field_placeholder('', true), 'created_at', {nested: nested_vals[1]}])
    if current_account.features_included?(:service_catalog)
      place_holders[:service_request] = [
        ['{{ticket.parent_ticket.service_requested_for}}', I18n.t('catalog.service_request.form.requested_for') , '', 'ticket_service_requested_for'],
        ['{{ticket.parent_ticket.service_request_cost}}', I18n.t('cmdb.contract.total_cost') , I18n.t('dispatch.service_request_cost'), 'ticket_service_request_cost'],
        ['{{ticket.parent_ticket.service_request_item_names}}', I18n.t('itil.ticket.approvals.requested_items') , '', 'ticket_service_request_item_names'],
        ['{{ticket.parent_ticket.service_item_fields}}', I18n.t('dispatch.service_item_fields') , I18n.t('dispatch.service_item_fields_info'), 'ticket_service_item_fields'],
        ['{{ticket.parent_ticket.visible_service_item_fields}}', I18n.t('dispatch.visible_service_item_fields') , I18n.t('dispatch.visible_service_item_fields_info'), 'ticket_visible_service_item_fields']
      ]
    end
    add_system_date_iso_placeholder(place_holders)
    place_holders[:tickets].reject!(&:blank?)
    add_account_url_placeholder(place_holders)
    place_holders
	end

	def parent_change_ticket_requester_placeholders(mod_name, basic_info = false, additional_info = false)
		placeholders = []
		if basic_info
			placeholders << ['{{ticket.parent_change.requester.name}}',     I18n.t('requester_name'),       I18n.t('itil.email_notifications.placeholders.name_of_requester', module: mod_name),         'change_requester_name']
			placeholders << ['{{ticket.parent_change.requester.email}}',    I18n.t('requester_email'),      I18n.t('itil.email_notifications.placeholders.requester_email'),         'change_requester_email']
		end
		placeholders << add_placeholders_details('ticket.parent_change.requester.reporting_manager', 'user.reporting_manager',  'reporting_manger') if additional_info
		placeholders
	end

	def parent_change_ticket_placeholders
    mod_name = I18n.t('ticket.change').freeze
    renamed_change_fields = Itil::ChangeField.change_fields_custom_labels
    if !Account.current.old_sandbox?
      basic_information_group = Account.current.user_basic_info_field_group
      additional_information_group = Account.current.user_additional_info_field_group
    end
		place_holders = {
	      :changes =>[ 
	      	         ['{{ticket.parent_change.id}}',           I18n.t('change_fields.fields.change_id') ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => mod_name),        'change_id'],
				     ['{{ticket.parent_change.subject}}',          I18n.t('change_fields.fields.subject'),          I18n.t('itil.email_notifications.placeholders.subject', :module => mod_name),        'change_subject'],
				     ['{{ticket.parent_change.description}}',      I18n.t('change_fields.fields.description'),        I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'change_description'],
				     ['{{ticket.parent_change.url}}',           I18n.t('itil.email_notifications.placeholders.url', :module => mod_name) ,             I18n.t('itil.email_notifications.placeholders.url_path', :module => mod_name),         'change_url'],
				     ['{{ticket.parent_change.approval.comments}}', I18n.t('itil.email_notifications.placeholders.approval_comments'), I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments'],
				     ['{{ticket.parent_change.approval.last_approver_name}}', I18n.t('itil.email_notifications.placeholders.last_approver_name'), I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name', {nested: add_placeholders_details('ticket.parent_change.approval.last_approver', 'itil.email_notifications.placeholders.last_approver', 'last_approver', true)}],
				     add_placeholders_details('ticket.parent_change.department_head', 'itil.departments.department_head',  'department_head'),
				     add_workspace_placeholder('ticket.parent_change')
				     ],
	      :change_fields => [
				     ['{{ticket.parent_change.status}}',         renamed_change_fields[:status], renamed_field_placeholder(:status),         'change_status'],
				     ['{{ticket.parent_change.impact}}',         renamed_change_fields[:impact], renamed_field_placeholder(:impact),         'change_impact'],
				     ['{{ticket.parent_change.priority}}',       renamed_change_fields[:priority], renamed_field_placeholder(:priority),        'change_priority'],
				     ['{{ticket.parent_change.risk}}',      renamed_field_placeholder(:risk), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:risk]}",          'change_risk'],
				     ['{{ticket.parent_change.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "Change"),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "#{mod_name}'s"),        'change_agent_name'],
				     ['{{ticket.parent_change.type}}',      renamed_field_placeholder(:change_type), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:change_type]}",          'change_type'],
					 ['{{ticket.parent_change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
					 ['{{ticket.parent_change.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name', module: mod_name), I18n.t('itil.email_notifications.placeholders.group_name', module: mod_name), 'change_group']
				     ],
		  requester:
			if !Account.current.old_sandbox?
				{
					basic_information_group.id.to_s => {
					name: basic_information_group.name,
					label: basic_information_group.label,
					visibility: basic_information_group.visibility,
					placeholders: parent_change_ticket_requester_placeholders(mod_name, true, false)
				},
					additional_information_group.id.to_s => {
						name: additional_information_group.name,
						label: additional_information_group.label,
						visibility: additional_information_group.visibility,
						placeholders: parent_change_ticket_requester_placeholders(mod_name, false, true)
					}
				}
			else
				parent_change_ticket_requester_placeholders(mod_name, true, true)
			end,
	      :helpdesk => [
	                 ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
	                 ],
	     :system_fields => [
        			 ['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
      				 ]
	    }
		Workspace.current.change_fields_from_cache.select { |field| !field.is_default_field? }.each do |custom_field|
			name = custom_field.name[0..custom_field.name.rindex('_') - 1]
			nested_vals = custom_date_field?(custom_field) ? [["{{ticket.parent_change.#{name}_iso}}", "#{custom_field.label} ISO", "#{custom_field.label} ISO (Custom Field)", "change_#{name}_iso"]] : []
			place_holders[:change_fields] << ["{{ticket.parent_change.#{name}}}", custom_field.label, get_field_placeholder("#{custom_field.label} (Custom Field)", custom_date_field?(custom_field)), "change_#{name}", {nested: nested_vals}]
		end

		nested_vals = [[['{{ticket.parent_change.planned_start_date_iso}}', "#{renamed_change_fields[:planned_start_date]} ISO", "#{renamed_field_placeholder(:planned_start_date)}_iso", 'planned_start_date_iso']], [['{{ticket.parent_change.planned_end_date_iso}}', "#{renamed_change_fields[:planned_end_date]} ISO", "#{renamed_field_placeholder(:planned_end_date)}_iso", 'planned_end_date_iso']], [['{{ticket.parent_change.created_at_iso}}', I18n.t('itil.change.filers.sort_fields.created_at_iso'), "", 'created_at_iso']]]
		place_holders[:change_fields].insert(4,  ['{{ticket.parent_change.planned_start_date}}', renamed_change_fields[:planned_start_date], get_field_placeholder(renamed_field_placeholder(:planned_start_date), true), 'planned_start_date', {nested: nested_vals[0]}])
		place_holders[:change_fields].insert(5, ['{{ticket.parent_change.planned_end_date}}', renamed_change_fields[:planned_end_date], get_field_placeholder(renamed_field_placeholder(:planned_end_date), true), 'planned_end_date', {nested: nested_vals[1]}])
		place_holders[:change_fields].insert(10, ['{{ticket.parent_change.created_at}}', I18n.t('itil.change.filers.sort_fields.date_created'), get_field_placeholder('', true), 'created_at', {nested: nested_vals[2]}])
		add_system_date_iso_placeholder(place_holders)
		add_account_url_placeholder(place_holders)
		place_holders[:changes].reject!(&:blank?)
		place_holders
	end

	def parent_change_problem_requester_placeholders(mod_name, basic_info = false, additional_info = false)
		placeholders = []
		if basic_info
			placeholders << ['{{problem.parent_change.requester.name}}',     I18n.t('requester_name'),       I18n.t('itil.email_notifications.placeholders.name_of_requester', module: mod_name),         'change_requester_name']
			placeholders << ['{{problem.parent_change.requester.email}}',    I18n.t('requester_email'),      I18n.t('itil.email_notifications.placeholders.requester_email'),         'change_requester_email']
		end
		add_placeholders_details('problem.parent_change.requester.reporting_manager', 'user.reporting_manager',  'reporting_manger') if additional_info
		placeholders
	end

	def parent_change_problem_placeholders
    mod_name = I18n.t('ticket.change').freeze
    renamed_change_fields = Itil::ChangeField.change_fields_custom_labels
    if !Account.current.old_sandbox?
      basic_information_group = Account.current.user_basic_info_field_group
      additional_information_group = Account.current.user_additional_info_field_group
    end
		place_holders = {
	      :changes =>[ 
	      	         ['{{problem.parent_change.id}}',           I18n.t('change_fields.fields.change_id') ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => mod_name),        'change_id'],
				     ['{{problem.parent_change.subject}}',          I18n.t('change_fields.fields.subject'),          I18n.t('itil.email_notifications.placeholders.subject', :module => mod_name),        'change_subject'],
				     ['{{problem.parent_change.description}}',      I18n.t('change_fields.fields.description'),        I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'change_description'],
				     ['{{problem.parent_change.url}}',           I18n.t('itil.email_notifications.placeholders.url', :module => mod_name) ,             I18n.t('itil.email_notifications.placeholders.url_path', :module => mod_name),         'change_url'],
				     ['{{problem.parent_change.approval.comments}}', I18n.t('itil.email_notifications.placeholders.approval_comments'), I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments'],
				     ['{{problem.parent_change.approval.last_approver_name}}', I18n.t('itil.email_notifications.placeholders.last_approver_name'), I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name', {nested: add_placeholders_details('problem.parent_change.approval.last_approver', 'itil.email_notifications.placeholders.last_approver', 'last_approver', true)}],
				     add_placeholders_details('problem.parent_change.department_head', 'itil.departments.department_head',  'department_head'),
				     add_workspace_placeholder('problem.parent_change')
				     ],
	      :change_fields => [
				     ['{{problem.parent_change.status}}',         renamed_change_fields[:status], renamed_field_placeholder(:status),         'change_status'],
				     ['{{problem.parent_change.impact}}',         renamed_change_fields[:impact], renamed_field_placeholder(:impact),         'change_impact'],
				     ['{{problem.parent_change.priority}}',       renamed_change_fields[:priority], renamed_field_placeholder(:priority),        'change_priority'],
				     ['{{problem.parent_change.risk}}',      renamed_field_placeholder(:risk), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:risk]}",          'change_risk'],
				     ['{{problem.parent_change.planned_start_date}}', renamed_change_fields[:planned_start_date], get_field_placeholder(renamed_field_placeholder(:planned_start_date), true), 'planned_start_date'],
             ['{{problem.parent_change.planned_end_date}}', renamed_change_fields[:planned_end_date], get_field_placeholder(renamed_field_placeholder(:planned_end_date), true), 'planned_end_date'],
				     ['{{problem.parent_change.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "Change"),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => "#{mod_name}'s"),        'change_agent_name'],
				     ['{{problem.parent_change.type}}',      renamed_field_placeholder(:change_type), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:change_type]}",          'change_type'],
					 ['{{problem.parent_change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
					 ['{{problem.parent_change.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), 'change_group']
				     ],
		  requester:
		  	if !Account.current.old_sandbox?
				{
					basic_information_group.id.to_s => {
					name: basic_information_group.name,
					label: basic_information_group.label,
					visibility: basic_information_group.visibility,
					placeholders: parent_change_problem_requester_placeholders(mod_name, true, false)
					},
					additional_information_group.id.to_s => {
						name: additional_information_group.name,
						label: additional_information_group.label,
						visibility: additional_information_group.visibility,
						placeholders: parent_change_problem_requester_placeholders(mod_name, false, true)
					}
				}
			else
				parent_change_problem_requester_placeholders(mod_name, true, true)
					end,
	      :helpdesk => [
	                 ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
	                 ],
	      :system_fields => [
        			 ['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
      				 ]
	    }
    Workspace.current.change_fields_from_cache.select { |field| !field.is_default_field? }.each do |custom_field|
      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
			nested_vals = custom_date_field?(custom_field) ? [["{{ticket.parent_change.#{name}_iso}}", "#{custom_field.label} ISO", "#{custom_field.label} ISO (Custom Field)", "change_#{name}_iso"]] : []
			place_holders[:change_fields] << ["{{problem.parent_change.#{name}}}", custom_field.label, get_field_placeholder("#{custom_field.label} (Custom Field)", custom_date_field?(custom_field)), "change_#{name}", nested: nested_vals]
    end
    nested_vals = [[['{{problem.parent_change.planned_start_date_iso}}', "#{renamed_change_fields[:planned_start_date]} ISO", "#{renamed_field_placeholder(:planned_start_date)}_iso", 'planned_start_date_iso']], [['{{problem.parent_change.planned_end_date_iso}}', "#{renamed_change_fields[:planned_end_date]} ISO", "#{renamed_field_placeholder(:planned_end_date)}_iso", 'planned_end_date_iso']]]
    place_holders[:change_fields].insert(4,  ['{{problem.parent_change.planned_start_date}}', renamed_change_fields[:planned_start_date], get_field_placeholder(renamed_field_placeholder(:planned_start_date), true), 'planned_start_date', {nested: nested_vals[0]}])
    place_holders[:change_fields].insert(5, ['{{problem.parent_change.planned_end_date}}', renamed_change_fields[:planned_end_date], get_field_placeholder(renamed_field_placeholder(:planned_end_date), true), 'planned_end_date', {nested: nested_vals[1]}])
    add_system_date_iso_placeholder(place_holders)
    place_holders[:changes].reject!(&:blank?)
    add_account_url_placeholder(place_holders)
	place_holders
	end

	def release_placeholders
		mod_name = I18n.t('ticket.release').freeze
		hr_data_management_supported = Account.current.old_sandbox? ? false : true
		if hr_data_management_supported
			basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
		end
		place_holders = {
	      :releases => [ 
	                    ['{{release.id}}',           I18n.t('release_fields.fields.release_id') ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => mod_name),        'release_id'],
	                    ['{{release.subject}}',          I18n.t('release_fields.fields.subject'),          I18n.t('itil.email_notifications.placeholders.subject', :module => mod_name),        'release_subject'],
	                    ['{{release.description}}',      I18n.t('release_fields.fields.description'),        I18n.t('itil.email_notifications.placeholders.description', :module => mod_name),         'release_description'],
	                    ['{{release.url}}',          I18n.t('itil.email_notifications.placeholders.url', module: mod_name) ,            I18n.t('itil.email_notifications.placeholders.url_path', module: mod_name),         'release_url'],
	                    add_workspace_placeholder('release')
	                  ],
	      :release_fields => [             
	                    ['{{release.status}}',         I18n.t('release_fields.fields.status') ,          I18n.t('itil.email_notifications.placeholders.status', :module => mod_name),         'release_status'],
	                    ['{{release.type}}',         I18n.t('release_fields.fields.release_type') ,          I18n.t('itil.email_notifications.placeholders.type', :module => mod_name),         'release_type'],
	                    ['{{release.priority}}',         I18n.t('release_fields.fields.priority') ,         I18n.t('itil.email_notifications.placeholders.priority', :module => mod_name),        'release_priority'],
	                    ['{{release.department}}', msp_content_change('itil.release.placeholder.release_department'),  msp_content_change('itil.release.placeholder.release_department_title'), 'release_department_name'],
	                    ['{{release.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), I18n.t('itil.email_notifications.placeholders.group_name',:module => mod_name), 'release_group']
	                  ],
	      requester:
			if hr_data_management_supported
				{
					basic_information_group.id.to_s => {
					name: basic_information_group.name,
					label: basic_information_group.label,
					visibility: basic_information_group.visibility,
					placeholders: pcr_placeholders('release', mod_name, true, false)
					},
					additional_information_group.id.to_s => {
						name: additional_information_group.name,
						label: additional_information_group.label,
						visibility: additional_information_group.visibility,
						placeholders: pcr_placeholders('release', mod_name, false, true)
					}
				}
			else
				pcr_placeholders('release', mod_name, true, true)
			end,
	      :helpdesk => [
	                    ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
	                ]
	    }
	    place_holders[:release_fields] << construct_category_field_placeholders(:release) if current_account.features_included?(:default_category)
	    Workspace.current.release_fields_from_cache.select { |field| !field.is_default_field? }.each do |custom_field|
	      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
	      nested_vals = custom_date_field?(custom_field) ? [["{{release.#{name}_iso}}", "#{custom_field.translated_label} iso", "#{custom_field.label} iso (Custom Field)", "release_#{name}_iso"]] : []
	      place_holders[:release_fields] << ["{{release.#{name}}}", custom_field.translated_label, get_field_placeholder("#{custom_field.label} (Custom Field)", custom_date_field?(custom_field)), "release_#{name}", {nested: nested_vals}] unless name == "type"
	    end
		associated_asset_placeholders("release", place_holders[:releases])
		place_holders[:releases] << ['{{release.total_billable_hrs}}', I18n.t('admin.placeholders.billable_hrs'), "", 'total_billable_hrs']
		place_holders[:releases] << ['{{release.total_non_billable_hrs}}', I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs']
		place_holders[:releases] << ['{{release.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'release_task_dependency_status']

		add_ids_placeholder(:releases, 'release', place_holders, hr_data_management_supported)
		if Account.current.workload_management_enabled?
			planned_nested_vals = [[['{{release.planned_start_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_start_date', module: mod_name)}_iso", 'planned_start_date_iso']], [['{{release.planned_end_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_end_date', module: mod_name)}_iso", 'planned_end_date_iso']]]
			place_holders[:release_fields].push(['{{release.planned_start_date}}', I18n.t('itil.release.fields.planned_start_date'), get_field_placeholder(I18n.t('itil.email_notifications.placeholders.planned_start_date', module: mod_name), true), 'planned_start_date', { nested: planned_nested_vals[0] }])
	    place_holders[:release_fields].push(['{{release.planned_end_date}}', I18n.t('itil.release.fields.planned_end_date'), get_field_placeholder(I18n.t('itil.email_notifications.placeholders.planned_end_date', module: mod_name), true), 'planned_end_date', { nested: planned_nested_vals[1] }])
			place_holders[:release_fields].push(['{{release.planned_effort}}', I18n.t('itil.release.fields.planned_effort'), I18n.t('itil.email_notifications.placeholders.planned_effort', module: mod_name), 'planned_effort' ])
		end
		add_account_url_placeholder(place_holders)
		place_holders[:releases].reject!(&:blank?)
	    place_holders
	end

	def asset_requester_placeholders(association_name, basic_info = false, additional_info = false)
		placeholders = []
		if basic_info
			placeholders << ["{{#{association_name}.used_by_name}}", I18n.t("contact_name"), '', 'asset_requester_name']
			placeholders << ["{{#{association_name}.requester.firstname}}", I18n.t("requester_first_name"), '', 'asset_requester_firstname']
			placeholders << ["{{#{association_name}.requester.lastname}}", I18n.t("requester_last_name"), '', 'asset_requester_lastname']
			placeholders << ["{{#{association_name}.used_by_email}}", I18n.t("custom_reports.ticket.field.req_email"), "", 'asset_requester_email']
		end
		if additional_info
			placeholders << ["{{#{association_name}.requester.phone}}", I18n.t("requester_phone_no"), "", 'asset_requester_phone']
			placeholders << ["{{#{association_name}.requester.address}}", I18n.t("requester_address"),   "", 'asset_requester_address']
		end
		placeholders
	end

  def asset_placeholders(asset_type_id)
  	asset_properties = Asset::FieldsWrapper.new.workflow_fields('placeholder')
    placeholders = {
      asset_properties: asset_properties,
    }
		placeholders.merge!(common_asset_wf_placeholders)
    add_system_date_iso_placeholder(placeholders)
    asset_type_fields_placeholders(asset_type_id, placeholders[:asset_properties]) unless asset_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID
    placeholders[:asset_properties].reject!(&:blank?)
    add_account_url_placeholder(placeholders)
    placeholders
	end

	def common_asset_wf_placeholders
		hr_data_management_supported = Account.current.old_sandbox? ? false : true
		if hr_data_management_supported
			basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
		end
		asset_type = ::Account.current.itam_powered_from_device42? ? 'inventory' : 'asset'
		asset_wf_placeholders = {
			requester:
				if hr_data_management_supported
					{
						basic_information_group.id.to_s => {
							name: basic_information_group.name,
							label: basic_information_group.label,
							visibility: basic_information_group.visibility,
							placeholders: asset_requester_placeholders(asset_type, true, false)
						},
						additional_information_group.id.to_s => {
							name: additional_information_group.name,
							label: additional_information_group.label,
							visibility: additional_information_group.visibility,
							placeholders: asset_requester_placeholders(asset_type, false, true)
						}
					}
				else
					asset_requester_placeholders(asset_type, true, true)
				end,
			helpdesk: [
				['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']
			],
			system_fields: [
				['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
			]
		}
		asset_wf_placeholders
	end

  def application_user_placeholders
    placeholders = {
      application_fields: [
        ['{{applicationuser.application.name}}', I18n.t("export_data.fields.sam.application.name"), '', 'application_user.application.name'],
        ['{{applicationuser.application.description}}', I18n.t("export_data.fields.sam.application.description"), '', 'application_user.application.description'],
        ['{{applicationuser.application.workspace_name}}', I18n.t("export_data.fields.sam.application.workspace"), '', 'application_user.application.workspace_name'],
        ['{{applicationuser.application.status_name}}', I18n.t("export_data.fields.sam.application.status"), '', 'application_user.application.status_name'],
        ['{{applicationuser.application.type_name}}', I18n.t("export_data.fields.sam.application.type"), '', 'application_user.application.type_name'],
        ['{{applicationuser.application.category_name}}', I18n.t("export_data.fields.sam.application.category"), '', 'application_user.application.category_name'],
        ['{{applicationuser.application.manufacturer_name}}', I18n.t("export_data.fields.sam.application.publisher"), '', 'application_user.application.manufacturer_name'],
        ['{{applicationuser.application.installation_count}}', I18n.t("export_data.fields.sam.application.installation_count"), '', 'application_user.application.installation_count'],
        ['{{applicationuser.application.user_count}}', I18n.t("export_data.fields.sam.application.user_count"), '', 'application_user.application.user_count'],
        ['{{applicationuser.application.contract_value}}', I18n.t("export_data.fields.sam.application.contract_value"), '', 'application_user.application.contract_value'],
        ['{{applicationuser.application.manager_email}}', I18n.t("export_data.fields.sam.application.managed_by_email"), '', 'application_user.application.manager_email'],
        ['{{applicationuser.application.notes}}', I18n.t("export_data.fields.sam.application.notes"), '', 'application_user.application.notes'],
        ['{{applicationuser.application.source_names}}', I18n.t("export_data.fields.sam.application.sources"), '', 'application_user.application.source_names'],
        ['{{applicationuser.application.created_at}}', I18n.t("cmdb.labels.created_at"), get_field_placeholder('', true), 'application_user.application.'],
        ['{{applicationuser.application.updated_at}}', I18n.t("cmdb.labels.updated_at"), get_field_placeholder('', true), 'application_user.application.']
      ],
      application_user_fields: [
        ['{{applicationuser.user_name}}', I18n.t("export_data.fields.sam.application_user.user_name"), '', 'application_user.user_name'],
        ['{{applicationuser.user_department_name}}', I18n.t("export_data.fields.sam.application_user.department"), '', 'application_user.user_department_name'],
        ['{{applicationuser.sources}}', I18n.t("export_data.fields.sam.application.sources"), '', 'application_user.sources'],
        ['{{applicationuser.first_used}}', I18n.t("export_data.fields.sam.application_user.first_used"), get_field_placeholder('', true), 'application_user.first_used'],
        ['{{applicationuser.last_used}}', I18n.t("export_data.fields.sam.application_user.last_used"), get_field_placeholder('', true), 'application_user.last_used'],
        ['{{applicationuser.allocated_date}}', I18n.t("export_data.fields.sam.application_user.assigned_on"), get_field_placeholder('', true), 'application_user.allocated_date'],
        ['{{applicationuser.license_name}}', I18n.t("cmdb.contract.name"), '', 'application_user.license_name'],
        ['{{applicationuser.user_state}}', I18n.t("state"), '', 'application_user.user_state'],
        ['{{applicationuser.usage_percentage}}', I18n.t("export_data.fields.sam.application_user.usage_percentage"), '', 'application_user.usage_percentage']
      ],
      helpdesk: [
        ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']
      ],
      system_fields: [
        ['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), get_field_placeholder('', true), 'current_date_and_time']
      ]
    }
    associated_user_for_software_user_placeholders("applicationuser", placeholders)
    add_system_date_iso_placeholder(placeholders)
    add_account_url_placeholder(placeholders)
    placeholders
  end

  def associated_user_for_software_user_placeholders(association_name, placeholders, module_name = 'application_user')
    user_placeholders = [
      ["{{#{association_name}.user.name}}", I18n.t("user_name"), '', "#{module_name}.user.name"],
      ["{{#{association_name}.user.first_name}}", I18n.t("user_first_name"), '', "#{module_name}.user.first_name"],
      ["{{#{association_name}.user.last_name}}", I18n.t("user_last_name"), '', "#{module_name}.user.last_name"],
      ["{{#{association_name}.user.email}}", I18n.t("user_email"), "", "#{module_name}.user.email"],
      ["{{#{association_name}.user.phone}}", I18n.t("user_phone_no"), "", "#{module_name}.user.phone"],
      ["{{#{association_name}.user.address}}", I18n.t("user_address"),   "", "#{module_name}.user.address"],
    ]
    current_account.contact_form.public_contact_fields_from_cache.select { |f| !f.default_field? }.each do |user_field|
      name = user_field.name
      label = user_field.label
      user_placeholders << ["{{#{association_name}.user.#{name}}}", label, label, "#{module_name}_#{name}"]
    end
    placeholders.merge!(
      user: (placeholders[:user] || []).concat(user_placeholders),
      )
  end

		# Using bracket notation (asset['field_name']) instead of dot notation (asset.field_name)
		# because dot notation fails for non-English characters, spaces, or special characters.
		# Reference: https://www.afat.com.tr/blog/shopify-liquid-secrets-when-to-dot-notation-and-when-to-bracket-notation

  def asset_type_fields_placeholders(asset_type_id, placeholder_array)
    asset_type = Cmdb::CiType.find_from_cache(id: asset_type_id)
    asset_type.get_path_fields.each do |type|
        placeholder_array << ['' , type[:ci_type_name], '', AssetWorkflowUtil::PLACEHOLDER_SEPARATOR]
        type[:ci_field].each do |field|
        	placeholder_text = (AssetWorkflowUtil::SPECIAL_PLACEHOLDER_FIELDS.include?(field.field_type) ? "{{asset['#{field.label.parameterize('_')}_name']}}" : "{{asset['#{Cmdb::CmdbHelper.custom_parameterize(field.label)}']}}")
          if(field.field_type == 'nested_field')
            nested_values = []
            field.nested_fields.each { |nest| nested_values << ["{{asset['#{Cmdb::CmdbHelper.custom_parameterize(nest.label)}']}}", nest.label, '', "asset['#{nest.name}']"] }
            placeholder_array << [placeholder_text, field.label, '', "asset['#{field.name}']", { nested: nested_values }]
          elsif custom_date_field?(field)
			      nested_vals = [["{{asset['#{Cmdb::CmdbHelper.custom_parameterize(field.label)}_iso']}}", "#{field.label} ISO", '', "asset['#{field.name}_iso']"]]
          	placeholder_array << [placeholder_text, field.label, get_field_placeholder('', true), "asset['#{field.name}']", {nested: nested_vals}]
					elsif field.col_type.eql?("date")
						placeholder_array << [placeholder_text, field.label, get_field_placeholder('', true), "asset['#{field.name}']"]
          else
            placeholder_array << [placeholder_text, field.label, '', "asset['#{field.name}']"]
          end
        end
    end
  end

	ASSET_LABELS = ["display_name","asset_tag","used_by","managed_by","department","company","location","serial_number","ip_address"].freeze

	def asset_label_placeholders
		ASSET_LABELS.map { |label| 
			((label.eql? "department") && msp_enabled? ) ? ["{{asset.company}}",I18n.t("integrations.asset_label_designer.placeholders.company"),'',label] : ["{{asset.#{label}}}", I18n.t("integrations.asset_label_designer.placeholders.#{label}"), '', label] unless (label.eql? "company")
		}.compact
	end

	def asset_place_holders_to_attr_name
		ASSET_LABELS.each_with_object({}) { |label, h| h["{{asset.#{label}}}"] = label }
	end

	def onboarding_placeholders
		# Employee Onboarding Placeholders
		placeholders = {}
		if current_account.features_included?(:employee_onboarding)
			if (eob_form = current_account.employee_onboarding_form).present?
				return placeholders if eob_form.form_data[:fields].empty?
				current_account.onboarding_actors_from_cache.each do |actor|
					if (actor_placeholder = eob_form.fetch_placeholders(actor[:id])).present?
						placeholders[actor[:name]] = []
						actor_placeholder.each do |placeholder|
							nested_vals = []
							if placeholder['type'] == CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]
								nested_vals = [["{{ticket.onboarding_request.actor_#{actor[:id]}.#{placeholder["field"]}_iso}}" , "#{placeholder["label"]} ISO", '', "#{placeholder["field"]}_iso"]]
							elsif ServiceForm::LOOKUP_FIELD_KEYS.include?(placeholder['type'])
								nested_vals << ["{{ticket.onboarding_request.actor_#{actor[:id]}.#{placeholder["field"]}_id}}" , I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: placeholder["label"]), '', "#{placeholder["field"]}_id"]
	        					nested_vals << ["{{ticket.onboarding_request.actor_#{actor[:id]}.#{placeholder["field"]}_email}}" , I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: placeholder["label"]), '', "#{placeholder["field"]}_email"] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(placeholder['data_source'].to_i)
							end
							placeholders[actor[:name]] << ["{{ticket.onboarding_request.actor_#{actor[:id]}.#{placeholder["field"]}}}", placeholder["label"], get_field_placeholder('', placeholder["date_time_field"]), placeholder["field"], {nested: nested_vals}]

						end
					end
				end
			end
		end
		placeholders.empty? ? {} : {onboarding_request: placeholders}
	end

  def task_placeholders(parent_type = nil)
    placeholders = {
      tasks: [
        ['{{ittask.id}}', I18n.t('itil.email_notifications.placeholders.task.id'), I18n.t('itil.email_notifications.tooltips.task.id'), 'task_id'],
        ['{{ittask.title}}', I18n.t('itil.email_notifications.placeholders.task.title'), I18n.t('itil.email_notifications.tooltips.task.title') , 'task_title'],
        ['{{ittask.description}}', I18n.t('itil.email_notifications.placeholders.task.desc'), I18n.t('itil.email_notifications.tooltips.task.desc'), 'task_description'],
        ['{{ittask.url}}', I18n.t('itil.email_notifications.placeholders.task.url'), I18n.t('itil.email_notifications.tooltips.task.url'), 'task_url'],
        ['{{ittask.start_date}}', I18n.t('itil.email_notifications.placeholders.task.start_date'), get_field_placeholder(I18n.t('itil.email_notifications.tooltips.task.start_date'), true), 'task_start_date'],
        ['{{ittask.due_date}}', I18n.t('itil.email_notifications.placeholders.task.due_date'), get_field_placeholder(I18n.t('itil.email_notifications.tooltips.task.due_date'), true), 'task_due_date'],
        ['{{ittask.group.name}}', I18n.t('itil.email_notifications.placeholders.task.group'), I18n.t('itil.email_notifications.tooltips.task.group'), 'task_group_name'],
        ['{{ittask.user.name}}', I18n.t('itil.email_notifications.placeholders.task.creator'), I18n.t('itil.email_notifications.tooltips.task.creator'), 'task_user_name'],
        ['{{ittask.agent.name}}', I18n.t('itil.email_notifications.placeholders.task.owner'),  I18n.t('itil.email_notifications.tooltips.task.owner'),  'task_agent_name'],
        ['{{ittask.status}}', I18n.t('itil.email_notifications.placeholders.task.status'), I18n.t('itil.email_notifications.tooltips.task.status') ,  'task_status'],
        add_workspace_placeholder('ittask')
      ],
      helpdesk: [
        ['{{service_desk_name}}', I18n.t('itil.email_notifications.placeholders.task.helpdesk'), I18n.t('itil.email_notifications.tooltips.task.helpdesk'), 'helpdesk_name']
      ],
      system_fields: [
        ['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time') , get_field_placeholder('', true), 'current_date_and_time']
      ]
    }
		if Account.current.workload_management_enabled?
			placeholders[:tasks].push(['{{ittask.planned_start_date}}', I18n.t('itil.task.planned_start_date'), get_field_placeholder(I18n.t('itil.email_notifications.tooltips.task.planned_start_date'), true), 'task_planned_start_date'])
			placeholders[:tasks].push(['{{ittask.planned_end_date}}', I18n.t('itil.task.planned_end_date'), get_field_placeholder(I18n.t('itil.email_notifications.tooltips.task.planned_end_date'), true), 'task_planned_end_date'])
			placeholders[:tasks].push(['{{ittask.planned_effort}}', I18n.t('itil.task.planned_effort'), I18n.t('itil.email_notifications.tooltips.task.planned_effort'), 'task_planned_effort'])
		end

		@all_task_custom_fields = Account.current.safe_send("#{parent_type}_task_form")&.custom_fields if parent_type.present?
		@all_task_custom_fields.each do |custom_field|
			name = custom_field.name
			placeholders[:tasks] << ["{{ittask.#{name}}}", Itil::ItTask.translate_value(custom_field.label), Itil::ItTask.translate_value(custom_field.label), "ittask_#{name}"]
		end

		placeholders[:tasks].push(['{{ittask.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank') , 'task_stack_rank']) if parent_type.present? && parent_type.to_sym.in?(%i(ticket problem change release))
    placeholders[:tasks].reject!(&:blank?)
    add_account_url_placeholder(placeholders)
	add_client_placeholders('ittask', placeholders)
    placeholders
  end

  def associated_asset_placeholders (module_type, place_holders)
    if Account.current.itam_powered_from_device42?
      place_holders.push(
        ["{{#{module_type}.associated_inventory_asset_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), 'associated_inventory_asset_ids'],
        ["{{#{module_type}.associated_inventory_asset_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), 'associated_inventory_asset_names'],
        ["{{#{module_type}.associated_inventory_device_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), 'associated_inventory_device_ids'],
        ["{{#{module_type}.associated_inventory_device_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), 'associated_inventory_device_names'],
        ["{{#{module_type}.associated_inventory_resource_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), 'associated_inventory_resource_ids'],
        ["{{#{module_type}.associated_inventory_resource_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), 'associated_inventory_resource_names'],
        ["{{#{module_type}.associated_business_service_ids}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), 'associated_business_service_ids'],
        ["{{#{module_type}.associated_business_service_names}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), 'associated_business_service_names']
      )
    else
      place_holders.push(
        ["{{#{module_type}.associated_asset_ids}}", I18n.t('itil.email_notifications.placeholders.associated_asset_ids'), I18n.t('itil.email_notifications.placeholders.associated_asset_ids'), 'associated_asset_ids', { field_type: 'text' }],
        ["{{#{module_type}.associated_asset_names}}", I18n.t('itil.email_notifications.placeholders.associated_asset_names'), I18n.t('itil.email_notifications.placeholders.associated_asset_names'), 'associated_asset_names', { field_type: 'text' }]
      )
    end
  end

	def offboarding_placeholders
		# Employee Offboarding Placeholders
		placeholders = {}
		return placeholders unless current_account.features_included?(:offboarding)
		initiator_form = current_account.employee_offboarding_form
		asset_form = current_account.offboarding_asset_form
		software_form = current_account.offboarding_software_form
		# Changing the key names for eof_forms will affect in place holder UI and will cause breakage for existing customers
		eof_forms = { initiator_fields: [initiator_form, ''] }
		# adding the safe check for asset and software forms in below lines, to aviod 500 issue in wf's for accounts where offboarding related forms are not present.
		# Offboarding related forms missing issue is being tracked in this FR: FS-170831
		eof_forms.merge!( { asset_fields: [asset_form, I18n.t("admin.placeholders.asset_fields")] } ) if asset_form && asset_form.active? && initiator_form.form_data[:asset_ticket_creation]
		eof_forms.merge!( { software_fields: [software_form, I18n.t("admin.placeholders.application_fields")] } ) if software_form && software_form.active? && initiator_form.form_data[:software_ticket_creation]
		return placeholders if eof_forms[:initiator_fields][0].blank? || eof_forms[:initiator_fields][0].form_data[:fields].empty?
		active_stakeholder_id = initiator_form.form_data[:active_stakeholder_id]
		eof_forms.each do |eof_form_name, eof_form_arr|
			fetch_placeholder_for_form(eof_form_name, eof_form_arr, active_stakeholder_id, placeholders)
		end
		placeholders.empty? ? {} : { offboarding_request: placeholders }
	end

	def fetch_placeholder_for_form(eof_form_name, eof_form_arr, active_stakeholder_id, placeholders)
		eof_form = eof_form_arr[0]
		eof_placeholder_category_name = eof_form_arr[1]
		actor_arr_hash = fetch_actor_arr_hash(active_stakeholder_id, eof_form_name, eof_form)
		actor_arr_hash.each do |actor|
			placeholder_category = (eof_form_name == :initiator_fields) ? "actor_#{actor[:id]}" : "actor_#{actor[:id]}.#{eof_form_name}"
			if (actor_placeholder = eof_form.fetch_placeholders(actor[:id])).present?
				placeholders[actor[:name]] ||= []
				placeholders[actor[:name]] << ['' , eof_placeholder_category_name, '', Offboarding::Constants::PLACEHOLDER_SEPARATOR] unless eof_form_name == :initiator_fields
				actor_placeholder.each do |placeholder|
					nested_vals = (placeholder['type'] == CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) ? [["{{ticket.offboarding_request.#{placeholder_category}.#{placeholder["field"]}_iso}}" , "#{placeholder["label"]} ISO", '', "#{placeholder["field"]}_iso"]] : []
					placeholders[actor[:name]] << ["{{ticket.offboarding_request.#{placeholder_category}.#{placeholder["field"]}}}", placeholder["label"], get_field_placeholder('', placeholder["date_time_field"]), placeholder["field"], {nested: nested_vals}]
				end
			end
		end
		placeholders
	end

	def fetch_actor_arr_hash(active_stakeholder_id, eof_form_name, eof_form)
		resultant_operator = (active_stakeholder_id.eql?(Offboarding::Constants::INITIATOR) || eof_form_name.eql?(:initiator_fields)) ? '==' : '!='
		current_account.offboarding_actors_from_cache(eof_form).select { |actr| actr[:id].safe_send(resultant_operator, Offboarding::Constants::INITIATOR) }
	end

  def associated_impacted_services_placeholders(place_holders)
    if Account.current.itam_powered_from_device42?
      place_holders.push(
        ['{{change.impacted_business_service_ids}}', I18n.t('itil.email_notifications.placeholders.impacted_business_service_ids'), I18n.t('itil.email_notifications.placeholders.impacted_business_service_ids'), 'impacted_business_service_ids'],
        ['{{change.impacted_business_service_names}}', I18n.t('itil.email_notifications.placeholders.impacted_business_service_names'), I18n.t('itil.email_notifications.placeholders.impacted_business_service_names'), 'impacted_business_service_names']
      )
    else
      place_holders.push(
        ['{{change.impacted_service_ids}}', I18n.t('itil.email_notifications.placeholders.impacted_service_ids'), I18n.t('itil.email_notifications.placeholders.impacted_service_ids'), 'impacted_service_ids'],
        ['{{change.impacted_service_names}}', I18n.t('itil.email_notifications.placeholders.impacted_service_names'), I18n.t('itil.email_notifications.placeholders.impacted_service_names'), 'impacted_service_names']
      )
    end
  end

	def extract_restricted_field_group_placeholders(json_data)
		liquid_expression_tokens = tokenize_liquid_expressions(json_data)
		return [] if liquid_expression_tokens.blank?

		extract_restricted_contact_fields(liquid_expression_tokens)
	end

	def extract_restricted_document_placeholders(json_data)
		liquid_expression_tokens = tokenize_liquid_expressions(json_data)
		return [] if liquid_expression_tokens.blank?
		extract_restricted_html_placeholders(liquid_expression_tokens)
	end

	private

	# rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

	def extract_restricted_html_placeholders(liquid_expression_tokens)
		liquid_expression_tokens = liquid_expression_tokens.uniq
		restricted_fields = liquid_expression_tokens.select { |token| HTML_PLACEHOLDERS.include?(token) }
		return [] if restricted_fields.blank?
		Rails.logger.error "Restricted fields found: #{restricted_fields.join(', ')}"
		restricted_fields.uniq
	end

	def requester_placeholder_key(module_name)
		if module_name == :ticket
			WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('requester_name_key').to_sym
		elsif module_name == 'task.journey'
			:parent_journey_requester
		else
			:requester
		end
	end

	def add_requester_placeholders(placeholders, mod, hr_data_management_supported = false)
		if hr_data_management_supported
			requester_fields = User.current.requester_placeholder_contact_fields
		else
			requester_fields = current_account.contact_form.contact_fields_from_cache
		end
		requester_key = requester_placeholder_key(mod)
		requester_placeholders = placeholders[requester_key]
		requester_fields.select { |f| !f.default_field? }.each do |user_field|
			user_field_group = user_field.user_field_group if hr_data_management_supported
			name = user_field.name
			label = user_field.label
			field_type = map_user_field_type_to_placeholder_type(user_field.field_type)
			nested_vals = user_field.field_type.to_s.eql?('custom_date') ? [[["{{#{mod}.#{requester_key}.#{name}_iso}}", "#{label} ISO", "#{label} ISO", "#{mod}_#{name}_iso", { field_type: 'text' }]], [["{{#{mod}.actual_requester.#{name}_iso}}", "#{label} ISO", "#{label} ISO", "#{mod}_#{name}_iso", { field_type: 'text' }]]] : [[], []]
			if hr_data_management_supported
				if requester_placeholders.key?(user_field_group.id.to_s)
					requester_key = (mod == Itil::EmailNotificationConstants::JRN_TASK_PLACEHOLDER) ? 'requester' : requester_key
					requester_placeholders[user_field_group.id.to_s][:placeholders] << ["{{#{mod}.#{requester_key}.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[0], field_type: field_type}]
				else
					requester_placeholders[user_field_group.id.to_s] = {
						name: user_field_group.name,
						label: user_field_group.label,
						visibility: user_field_group.visibility,
						placeholders: [["{{#{mod}.#{requester_key}.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[0], field_type: field_type}]]
					}
				end
			else
				requester_placeholders << ["{{#{mod}.#{requester_key}.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[0], field_type: field_type}]
			end

			if placeholders.include?(:requested_for)
				if mod == :ticket && hr_data_management_supported
					if placeholders[:requested_for].key?(user_field_group.id.to_s)
						placeholders[:requested_for][user_field_group.id.to_s][:placeholders] << ["{{#{mod}.actual_requester.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[1], field_type: field_type}]
					else
						placeholders[:requested_for][user_field_group.id.to_s] = {
							name: user_field_group.name,
							label: user_field_group.label,
							visibility: user_field_group.visibility,
							placeholders: [["{{#{mod}.actual_requester.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[1], field_type: field_type}]]
						}
					end
				elsif mod == Itil::EmailNotificationConstants::JRN_PLACEHOLDER && placeholders[:requested_for].key?(user_field_group.id.to_s)
					placeholders[:requested_for][user_field_group.id.to_s][:placeholders] << ["{{#{mod}.requested_for.#{name}}}", label, label, "#{mod}_#{name}", { field_type: field_type }]
				else
					placeholders[:requested_for] << ["{{#{mod}.actual_requester.#{name}}}", label, label, "#{mod}_#{name}", {nested: nested_vals[1], field_type: field_type}] if mod == :ticket
				end
			elsif placeholders[:parent_journey_requested_for].present? && placeholders[:parent_journey_requested_for].key?(user_field_group.id.to_s)
				placeholders[:parent_journey_requested_for][user_field_group.id.to_s][:placeholders] << ["{{#{mod}.requested_for.#{name}}}", label, label, "#{mod}_#{name}", { field_type: field_type }]
			end
		end
	end
	# rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

	def map_user_field_type_to_placeholder_type(user_field_type)
		{
			'custom_date' => 'date_time',
			'date' => 'date_time',
			'custom_paragraph' => 'paragraph',
			'paragraph' => 'paragraph',
			'custom_number' => 'number',
			'number' => 'number',
			'integer' => 'number',
			'custom_decimal' => 'decimal',
			'decimal' => 'decimal',
			'custom_checkbox' => 'checkbox',
			'checkbox' => 'checkbox',
			'dropdown' => 'dropdown',
			'custom_dropdown' => 'dropdown'
		}.fetch(user_field_type.to_s, 'text')
	end

	def add_ids_placeholder (mod_name, module_type, place_holders, hr_data_management_supported = false)
		additional_information_group = Account.current.user_additional_info_field_group
		requester_key = requester_placeholder_key(module_type.to_sym)
		requester_placeholders = place_holders[requester_key]
		if hr_data_management_supported
			requester_placeholders[additional_information_group.id.to_s][:placeholders] << ["{{#{module_type}.#{requester_key}.id}}", CustomTranslate.by_strategy('admin.placeholders.requester_id'), "", 'requester_id', { field_type: 'text' }]
		else
			requester_placeholders << ["{{#{module_type}.#{requester_key}.id}}", CustomTranslate.by_strategy('admin.placeholders.requester_id'), "", 'requester_id', { field_type: 'text' }]
		end
		place_holders[mod_name] << ["{{#{module_type}.agent.id}}", I18n.t('admin.placeholders.agent_id'), "", 'agent_id', { field_type: 'text' }]
		place_holders[mod_name] << ['{{event_performer_id}}', I18n.t('admin.placeholders.event_performer_id'), "", 'event_performer_id', { field_type: 'text' }]
		place_holders[mod_name] << ['{{event_performer_name}}', I18n.t('admin.placeholders.event_performer_name'), "", 'event_performer_name', { field_type: 'text' }]
		place_holders[mod_name] << ['{{event_performer_email}}', I18n.t('admin.placeholders.event_performer_email'), "", 'event_performer_email', { field_type: 'text' }]

		return unless place_holders.include?(:requested_for)
		if module_type == "ticket" && hr_data_management_supported
			place_holders[:requested_for][additional_information_group.id.to_s][:placeholders] << ["{{#{module_type}.actual_requester.id}}", I18n.t('admin.placeholders.requested_for_id'), "", 'requested_for_id', { field_type: 'text' }]
		else
			place_holders[:requested_for] << ["{{#{module_type}.actual_requester.id}}", I18n.t('admin.placeholders.requested_for_id'), "", 'requested_for_id', { field_type: 'text' }] if module_type == "ticket"
		end
	end

	def renamed_field_placeholder(field_name)
		@renamed_label ||= begin
			Itil::ChangeField.change_fields_custom_labels.each_with_object({}) { |(fld, label), hsh| hsh[fld] = "#{I18n.t('ticket.change')} #{CGI.unescape_html(label)}" }
		end
		@renamed_label[field_name]
	end

	def add_system_date_iso_placeholder(place_holders)
    place_holders[:system_fields][0].insert(4, {nested: [['{{current_date_and_time_iso}}', I18n.t('admin.placeholders.current_date_and_time_iso'), "", 'current_date_and_time_iso']]})
	end

	def custom_date_field?(field)
		field.field_type.eql?('custom_date')
	end

	def custom_date_time_field?(field)
		field_options = field.field_options.dup.symbolize_keys unless field.field_options.nil?
		custom_date_field?(field) && field_options[:date_only].eql?(false)
	end

  def associative_ticket_placeholders(association_name)
		placeholders = {}
		hr_data_management_supported = Account.current.old_sandbox? ? false : true
		associated_ticket_placeholders(association_name, placeholders)
		associated_requester_placeholders(association_name, placeholders)
    placeholders[:helpdesk] = [['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']]
		placeholders[:tickets] += WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('asset_placeholders', association_name)
		add_ids_placeholder(:tickets, association_name, placeholders, hr_data_management_supported)
		service_request_placeholders(association_name, placeholders)
		placeholders[:ticket_fields] << construct_category_field_placeholders(:ticket, association_name) if current_account.features_included?(:default_category)
    add_account_url_placeholder(placeholders)
		add_client_placeholders(association_name, placeholders)
    placeholders.merge!(onboarding_placeholders)
		placeholders.merge!(offboarding_placeholders)
  end

	def associated_ticket_placeholders(association_name, placeholders)
		ticket_placeholders = [
        ["{{#{association_name}.id}}", I18n.t("custom_reports.ticket.field.display_id"), '', 'ticket_id', { field_type: 'text' }],
        ["{{#{association_name}.subject}}", I18n.t("custom_reports.ticket.field.subject"), '', 'ticket_subject', { field_type: 'text' }],
        ["{{#{association_name}.description}}", I18n.t("custom_reports.ticket.field.description"), '', 'ticket_description', { field_type: 'paragraph' }],
        ["{{#{association_name}.url}}", I18n.t('dispatch.ticket_url'), I18n.t('dispatch.ticket_url_note'), 'ticket_url', { field_type: 'text' }],
        ["{{#{association_name}.public_url}}", I18n.t('dispatch.ticket_public_url'), I18n.t('dispatch.ticket_public_url_note'), 'ticket_public_url', { field_type: 'text' }],
        *add_portal_url(association_name),
        ["{{#{association_name}.tags}}", I18n.t('dispatch.tags'), '', 'ticket_tags', { field_type: 'text' }],
        ["{{#{association_name}.latest_public_comment}}", I18n.t('dispatch.last_public_comment'), '', 'ticket_latest_public_comment', { field_type: 'paragraph' }],
        ["{{#{association_name}.group.name}}", I18n.t('dispatch.group_name'), '', 'ticket_group_name', { field_type: 'text' }],
        ["{{#{association_name}.agent.name}}", I18n.t('dispatch.agent_name'), '', 'ticket_agent_name', { field_type: 'text' }],
        ["{{#{association_name}.agent.email}}", I18n.t('dispatch.agent_email'), "", 'ticket_agent_email', { field_type: 'text' }],
        ["{{#{association_name}.department}}", msp_content_change('dispatch.ticket_department'), '', 'ticket_department_name', { field_type: 'text' }],
        *add_approval_placeholders(association_name, true),
		add_workspace_placeholder(association_name),
				["{{#{association_name}.id_numeric}}", I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), 'id_numeric', { field_type: 'number' }],
				add_placeholders_details("#{association_name}.department_head", 'itil.departments.department_head',  'department_head_name'),
				["{{#{association_name}.total_billable_hrs}}", I18n.t('admin.placeholders.billable_hrs'), "", 'total_billable_hrs', { field_type: 'number' }],
				["{{#{association_name}.total_non_billable_hrs}}", I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs', { field_type: 'number' }]
		]
		default_fields_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
		ticket_field_placeholders = [
			["{{#{association_name}.status}}", default_fields_custom_label[:status] , '', 'ticket_status', { field_type: 'text' }],
			["{{#{association_name}.priority}}", default_fields_custom_label[:priority] , '', 'ticket_priority', { field_type: 'text' }],
			["{{#{association_name}.source}}", default_fields_custom_label[:source] , I18n.t('dispatch.ticket_source_note'), 'ticket_source', { field_type: 'text' }],
			["{{#{association_name}.total_non_billable_hrs}}", I18n.t('admin.placeholders.non_billable_hrs'), "", 'total_non_billable_hrs', { field_type: 'number' }]
      ]
    # Custom Field Placeholders
    ticket_custom_fields_placeholders(association_name, ticket_field_placeholders, true)

    nested_vals = [[["{{#{association_name}.due_by_time_iso}}", I18n.t("custom_reports.ticket.field.due_by_time_iso"), '', 'ticket_due_by_time_iso', { field_type: 'text' }]], [["{{#{association_name}.created_at_iso}}", I18n.t('itil.change.filers.sort_fields.created_at_iso'), '', 'created_at_iso', { field_type: 'text' }]]]
    ticket_placeholders.insert(6, ["{{#{association_name}.due_by_time}}", I18n.t("custom_reports.ticket.field.due_by_time"), get_field_placeholder('', true), 'ticket_due_by_time', {nested: nested_vals[0], field_type: 'text'}])
    ticket_field_placeholders.insert(4, ["{{#{association_name}.created_at}}", I18n.t('itil.change.filers.sort_fields.date_created'), get_field_placeholder('', true), 'created_at', {nested: nested_vals[1], field_type: 'date_time'}])
    # Custom content fields
    ticket_content_field_placeholders(association_name, ticket_field_placeholders)

		ticket_placeholders.concat(survey_placeholders(association_name))
    if current_account.urgency_impact_present?
      ticket_placeholders.concat([
        ["{{#{association_name}.urgency}}", default_fields_custom_label[:urgency], '', 'ticket_urgency', { field_type: 'text' }],
        ["{{#{association_name}.impact}}", default_fields_custom_label[:impact], '', 'ticket_impact', { field_type: 'text' }]
      ])
    end
		ticket_placeholders.push(['{{include_attachments}}', I18n.t("dispatch.include_attachments"), I18n.t("dispatch.include_attachments_title"), 'include_attachments', { field_type: 'text' }])
		placeholders.merge!(
			tickets: (placeholders[:tickets] || []).concat(ticket_placeholders),
			ticket_fields: (placeholders[:tickets] || []).concat(ticket_field_placeholders)
		)
	end

	def associated_requester_placeholders(association_name, placeholders, module_name = 'ticket')
    if !Account.current.old_sandbox?
      basic_information_group = Account.current.user_basic_info_field_group
			additional_information_group = Account.current.user_additional_info_field_group
    end
		if !Account.current.old_sandbox?
			requester_placeholders = {
				basic_information_group.id.to_s => {
				name: basic_information_group.name,
				label: basic_information_group.label,
				visibility: basic_information_group.visibility,
				placeholders:[
					["{{#{association_name}.requester.name}}", I18n.t("contact_name"), '', 'ticket_requester_name'],
					["{{#{association_name}.requester.firstname}}", I18n.t("requester_first_name"), '', 'ticket_requester_firstname'],
					["{{#{association_name}.requester.lastname}}", I18n.t("requester_last_name"), '', 'ticket_requester_lastname'],
					["{{#{association_name}.from_email}}", I18n.t("custom_reports.ticket.field.req_email"), "", 'ticket_requester_email'],
					["{{#{association_name}.requester.phone}}", I18n.t("requester_phone_no"), "", 'ticket_requester_phone']
				]},
			additional_information_group.id.to_s => {
				name: additional_information_group.name,
				label: additional_information_group.label,
				visibility: additional_information_group.visibility,
				placeholders: [
					["{{#{association_name}.requester.address}}", I18n.t("requester_address"),   "", 'ticket_requester_address'],
				["{{#{association_name}.requester.location_name}}", I18n.t("itil.email_notifications.placeholders.requester_location_name"),   "", 'ticket_requester_location_name'],
				add_placeholders_details("#{association_name}.requester.reporting_manager", 'user.reporting_manager',  'reporting_manager')
					]}
			}
		else
			requester_placeholders = [
				["{{#{association_name}.requester.name}}", I18n.t("contact_name"), '', 'ticket_requester_name'],
				["{{#{association_name}.requester.firstname}}", I18n.t("requester_first_name"), '', 'ticket_requester_firstname'],
				["{{#{association_name}.requester.lastname}}", I18n.t("requester_last_name"), '', 'ticket_requester_lastname'],
				["{{#{association_name}.from_email}}", I18n.t("custom_reports.ticket.field.req_email"), "", 'ticket_requester_email'],
				["{{#{association_name}.requester.phone}}", I18n.t("requester_phone_no"), "", 'ticket_requester_phone'],
				["{{#{association_name}.requester.address}}", I18n.t("requester_address"),   "", 'ticket_requester_address'],
				["{{#{association_name}.requester.location_name}}", I18n.t("itil.email_notifications.placeholders.requester_location_name"),   "", 'ticket_requester_location_name'],
				add_placeholders_details("#{association_name}.requester.reporting_manager", 'user.reporting_manager',  'reporting_manager')
			]
		end
    if !Account.current.old_sandbox?
			requested_for_placeholders = {
				basic_information_group.id.to_s => {
				name: basic_information_group.name,
				label: basic_information_group.label,
				visibility: basic_information_group.visibility,
				placeholders:[
					["{{#{association_name}.actual_requester.name}}", I18n.t("requested_for_name"), '', 'ticket_requester_name'],
          ["{{#{association_name}.actual_requester.firstname}}", I18n.t("requested_for_first_name"), '', 'ticket_requester_firstname'],
          ["{{#{association_name}.actual_requester.lastname}}", I18n.t("requested_for_last_name"), '', 'ticket_requester_lastname'],
          ["{{#{association_name}.actual_requester.email}}", I18n.t("custom_reports.ticket.field.req_for_email"), "", 'ticket_requester_email'],
          ["{{#{association_name}.actual_requester.phone}}", I18n.t("requested_for_phone_no"), "", 'ticket_requester_phone']
				]},
			additional_information_group.id.to_s => {
				name: additional_information_group.name,
				label: additional_information_group.label,
				visibility: additional_information_group.visibility,
				placeholders: [
					["{{#{association_name}.actual_requester.address}}", I18n.t("requested_for_address"),   "", 'ticket_requester_address'],
			["{{#{association_name}.actual_requester.location_name}}", I18n.t("itil.email_notifications.placeholders.requested_for_location_name"),   "", 'ticket_requester_location_name'],
			add_placeholders_details("#{association_name}.actual_requester.reporting_manager", 'user.reporting_manager',  'reporting_manager')
					]}
			}
		else
		requested_for_placeholders = [
			["{{#{association_name}.actual_requester.name}}", I18n.t("requested_for_name"), '', 'ticket_requester_name'],
			["{{#{association_name}.actual_requester.firstname}}", I18n.t("requested_for_first_name"), '', 'ticket_requester_firstname'],
			["{{#{association_name}.actual_requester.lastname}}", I18n.t("requested_for_last_name"), '', 'ticket_requester_lastname'],
			["{{#{association_name}.actual_requester.email}}", I18n.t("custom_reports.ticket.field.req_for_email"), "", 'ticket_requester_email'],
			["{{#{association_name}.actual_requester.phone}}", I18n.t("requested_for_phone_no"), "", 'ticket_requester_phone'],
			["{{#{association_name}.actual_requester.address}}", I18n.t("requested_for_address"),   "", 'ticket_requester_address'],
			["{{#{association_name}.actual_requester.location_name}}", I18n.t("itil.email_notifications.placeholders.requested_for_location_name"),   "", 'ticket_requester_location_name'],
			add_placeholders_details("#{association_name}.actual_requester.reporting_manager", 'user.reporting_manager',  'reporting_manager')
		]
    end

		if !Account.current.old_sandbox?
			requester_fields = User.current.fetch_viewable_fields
		else
			requester_fields = current_account.contact_form.contact_fields_from_cache
		end
			requester_fields.select { |f| !f.default_field? }.each do |user_field|
			user_field_group = user_field.user_field_group unless Account.current.old_sandbox?
			name = user_field.name
			label = user_field.label
			if !Account.current.old_sandbox?
				if requester_placeholders.key?(user_field_group.id.to_s)
					requester_placeholders[user_field_group.id.to_s][:placeholders] << ["{{#{association_name}.requester.#{name}}}", label, label, "#{module_name}_#{name}"]
				else
					requester_placeholders[user_field_group.id.to_s] = {
						name: user_field_group.name,
						label: user_field_group.label,
						visibility: user_field_group.visibility,
						placeholders: [["{{#{association_name}.requester.#{name}}}", label, label, "#{module_name}_#{name}"]]
					}
				end
			else
				requester_placeholders << ["{{#{association_name}.requester.#{name}}}", label, label, "#{module_name}_#{name}"]
			end
      if !Account.current.old_sandbox? && module_name == 'ticket'
        if requested_for_placeholders.key?(user_field_group.id.to_s)
          requested_for_placeholders[user_field_group.id.to_s][:placeholders] << ["{{#{association_name}.actual_requester.#{name}}}", label, label, "#{module_name}_#{name}"]
        else
          requested_for_placeholders[user_field_group.id.to_s] = {
						name: user_field_group.name,
						label: user_field_group.label,
						visibility: user_field_group.visibility,
						placeholders: [["{{#{association_name}.actual_requester.#{name}}}", label, label, "#{module_name}_#{name}"]]
					}
        end
      else
			  requested_for_placeholders << ["{{#{association_name}.actual_requester.#{name}}}", label, label, "#{module_name}_#{name}"]
      end
    end
    placeholders.merge!(
      {
        requester: (!Account.current.old_sandbox?) ?
          (placeholders[:requester] || {}).merge!(requester_placeholders) :
          (placeholders[:requester] || []).concat(requester_placeholders)
      },
      {
        requested_for: (!Account.current.old_sandbox?) ?
          (placeholders[:requested_for] || {}).merge!(requested_for_placeholders) :
          (placeholders[:requested_for] || []).concat(requested_for_placeholders)
      }
    )
	end

	def set_lookup_field_options(custom_field, options)
		return options unless Account.current&.esm_doc_list_view?

		if custom_field.respond_to?(:all_lookup_field?) && custom_field.all_lookup_field?
			options[:field_type] = 'lookup'
			options[:data_source] = custom_field.data_source if custom_field.respond_to?(:data_source)
		end
		options
	end

	def user_or_location_lookup_field?(custom_field)
		custom_field.all_lookup_field? && (custom_field.data_source == LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] || custom_field.data_source == LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations])
	end

	def get_custom_field_placeholder(custom_field, association_name, wf_exp_feature, nested_vals)
		name = custom_field.name[0..custom_field.name.rindex('_') - 1]
		nested_vals = [["{{#{association_name}.#{name}_iso}}", "#{custom_field.translated_label} ISO", "#{custom_field.label} ISO", "ticket_#{name}_iso", { nested: [], field_type: 'date_time' }]] if wf_exp_feature && custom_date_field?(custom_field)
		options = { nested: nested_vals }
		if custom_field.all_lookup_field?
			# Skip nested structure for lookup fields when esm_doc_list_view flag is enabled
			unless Account.current&.esm_doc_list_view?
				nested_vals << ["{{#{association_name}.#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: custom_field.translated_label), custom_field.label, "ticket_#{custom_field.id}", { field_type: 'text' }]
				nested_vals << ["{{#{association_name}.#{name}_email}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: custom_field.translated_label), custom_field.label, "ticket_#{custom_field.id}", { field_type: 'text' }] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(custom_field.data_source)
			end
			set_lookup_field_options(custom_field, options)
		end
		options[:field_type] ||= placeholder_field_type_for_custom_field(custom_field)
		["{{#{association_name}.#{name}}}", custom_field.translated_label, get_field_placeholder(custom_field.label, custom_date_time_field?(custom_field)), "ticket_#{name}", options]
	end

	def placeholder_field_type_for_custom_field(custom_field)
		type = custom_field.field_type.to_s.sub(/^custom_/, '')
		mapped_type = DocumentTemplateForm::FIELD_TYPE_MAPPING[type] || type
		return mapped_type if DocumentTemplateForm::CUSTOM_FIELDS_SUPPORTED.include?(mapped_type.to_sym)
		(custom_field.field_type == 'custom_paragraph') ? 'paragraph' : 'text'
	end

	def ticket_custom_fields_placeholders(association_name, ticket_field_placeholders, wf_exp_feature = false)
		@all_ticket_custom_fields ||= Workspace.current.all_ticket_custom_fields(exclude_archived: true)
    @all_ticket_custom_fields.each do |custom_field|
      next if !custom_field.is_a?(Helpdesk::TicketField)
			nested_vals = []
			if custom_field.nested_field?
				custom_field.nested_ticket_fields.each do |nested_field|
					name = nested_field.name[0..nested_field.name.rindex('_') - 1]
					nested_field_type = (nested_field.field_type == 'custom_paragraph') ? 'paragraph' : 'text'
					nested_vals << ["{{#{association_name}.#{name}}}", nested_field.translated_label, nested_field.label, "ticket_#{name}", { field_type: nested_field_type }]
				end
			end
      ticket_field_placeholders << get_custom_field_placeholder(custom_field, association_name, wf_exp_feature, nested_vals)
    end
  end

	def sr_shared_field_placeholders(association_name)
		return [] if Workspace.current.blank? || Workspace.current.global_workspace?

		reference_form = Workspace.current.service_catalog_reference_form
		return if reference_form.blank?

		shared_field_placeholders = []
		reference_form.active_fields.each do |shared_field|
			nested_vals = []
			if shared_field.dependent?
				shared_field.nested_fields.each do |nested_field|
					name = shared_field_placeholder_name(nested_field)
					nested_vals << ["{{#{association_name}.sf_#{name}}}", nested_field.label, nested_field.label, "#{association_name}_sf_#{name}"]
				end
			end
			shared_field_placeholders << get_custom_shared_field_placeholder(shared_field, association_name, nested_vals)
		end
		shared_field_placeholders
	end

	# Returns the placeholder key segment for shared field placeholders (e.g. "cf_foo" for "{{ticket.sf_cf_foo}}").
	# Must match resolution in TicketDrop#shared_field_mapping_key and PlaceholderTestHelper#build_shared_field_placeholder:
	# strip everything after the last underscore (e.g. "cf_foo_123456" => "cf_foo"). When name is nil/blank (e.g. some
	# nested/dependent fields), falls back to parameterized label so the UI does not crash; resolution uses derived
	# field name when shared field has no name.
	def shared_field_placeholder_name(field)
		return '' if field.nil?
		raw_name = field.try(:name)
		return (field.try(:label) || '').to_s.parameterize('_') if raw_name.blank?
		raw_name = raw_name.to_s
		idx = raw_name.rindex('_')
		idx ? raw_name[0..idx - 1] : raw_name
	end

	def get_custom_shared_field_placeholder(shared_field, association_name, nested_vals)
		name = shared_field_placeholder_name(shared_field)
		display_label = shared_field.respond_to?(:label_value) ? shared_field.label_value : shared_field.label
		placeholder_label = shared_field.content_field? ? shared_field.translated_content_field_label : shared_field.translated_label
		nested_vals = [["{{#{association_name}.sf_#{name}_iso}}", "#{placeholder_label} ISO", "#{display_label} ISO", "ticket_sf_#{name}_iso", { nested: [] }]] if shared_field.respond_to?(:date_time_field?) && shared_field.date_time_field?
		if shared_field.all_lookup_field?
			nested_vals << ["{{#{association_name}.sf_#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: placeholder_label), display_label, "ticket_sf_#{shared_field.id}"]
			nested_vals << ["{{#{association_name}.sf_#{name}_email}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: placeholder_label), display_label, "ticket_sf_#{shared_field.id}"] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(shared_field.data_source)
		end
		["{{#{association_name}.sf_#{name}}}", placeholder_label, get_field_placeholder(display_label, custom_date_time_field?(shared_field)), "#{association_name}_sf_#{name}", { nested: nested_vals }]
	end

  def ticket_content_field_placeholders(association_name, ticket_field_placeholders)
    Workspace.current.ticket_fields_from_cache.select { |field| field.content_field? && !field.deleted }.each do |custom_field|
      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      ticket_field_placeholders << ["{{#{association_name}.#{name}}}", custom_field.translated_label, "", "ticket_#{name}", { field_type: 'paragraph' }]
    end
  end

	def email_notifications_obj # adding this here, use of instance variables in helpers is not allowed.
		@email_notification
	end

	def service_request_placeholders(association_name, placeholders)
		return unless current_account.features_included?(:service_catalog)
		placeholders[:service_request] = [
			["{{#{association_name}.service_requested_for}}", "#{I18n.t('catalog.service_request.form.requested_for')}" , '', 'ticket_service_requested_for'],
			["{{#{association_name}.service_request_cost}}", "#{I18n.t('cmdb.contract.total_cost')}" , "#{I18n.t('dispatch.service_request_cost')}", 'ticket_service_request_cost'],
			["{{#{association_name}.service_request_item_names}}", "#{I18n.t('itil.ticket.approvals.requested_items')}" , '', 'ticket_service_request_item_names'],
			["{{#{association_name}.service_item_fields}}", "#{I18n.t('dispatch.service_item_fields')}" , "#{I18n.t('dispatch.service_item_fields_info')}", 'ticket_service_item_fields'],
			["{{#{association_name}.visible_service_item_fields}}", "#{I18n.t('dispatch.visible_service_item_fields')}" , "#{I18n.t('dispatch.visible_service_item_fields_info')}", 'ticket_visible_service_item_fields']
		]
	end

	def survey_placeholders(association_name)
		ticket_placeholders = []
    ticket_placeholders << ["{{#{association_name}.satisfaction_survey}}", 'Satisfaction survey', 'Includes satisfaction survey.', 'ticket_satisfaction_survey' ] if current_account.features_included?(:surveys) && @email_notification && !@email_notification.token.eql?(:requested_item_stage_change)
    ticket_placeholders << [ "{{#{association_name}.surveymonkey_survey}}", 'Surveymonkey survey', 'Includes text/link to survey in Surveymonkey', 'ticket_suverymonkey_survey', { field_type: 'text' }] if Integrations::SurveyMonkey.placeholder_allowed?(current_account)
		ticket_placeholders
	end

	def add_placeholders_details(name, label, assoc_name, approver = false, workflow_module = true)
		nested_vals = workflow_module ? [["{{#{name}.id}}", I18n.t("#{label}_id"), "", "#{assoc_name} ID", { field_type: 'text' }], ["{{#{name}.email}}", I18n.t("#{label}_email"), "", "#{assoc_name} Email", { field_type: 'text' }]] : []
		return nested_vals if approver
		["{{#{name}.name}}", I18n.t("#{label}"), "", "#{assoc_name}", {nested: nested_vals, field_type: 'text'}]
	end

	def add_workspace_placeholder(module_name)
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('workspace_placeholders', module_name)
	end

	def add_client_placeholders(module_name, placeholders)
		placeholders.merge!(WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('client_placeholders', module_name))
	end

	def add_portal_url(module_name)
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('portal_url_placeholder', module_name)
	end

	def add_approval_placeholders(module_name = '', wf_placeholder = false)
		return [] if WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('skip_approval_placeholders?')
		prefix = wf_placeholder ? "#{module_name}.approval" : 'approval'
		[
			["{{#{prefix}.url}}", I18n.t('dispatch.ticket_approval_url'), '', 'approval_url', { field_type: 'text' }],
			["{{#{prefix}.portal_url}}", I18n.t('dispatch.ticket_approval_portal_url'), '', 'approval_portal_url', { field_type: 'text' }],
			["{{#{prefix}.comments}}", I18n.t('itil.email_notifications.placeholders.approval_comments'),
			I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments', { field_type: 'paragraph' }],
			["{{#{prefix}.last_approver_name}}", I18n.t('itil.email_notifications.placeholders.last_approver_name'),
			I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name',
			{ nested: add_placeholders_details("#{module_name}.approval.last_approver", 'itil.email_notifications.placeholders.last_approver', 'last_approver', true), field_type: 'text' }]
		]
	end

	def add_account_url_placeholder(placeholders)
		placeholders[:helpdesk] << [ '{{service_desk_url}}', I18n.t('dispatch.helpdesk_url'),  I18n.t('itil.email_notifications.placeholders.helpdesk_url'), 'helpdesk_url', { field_type: 'text' }]
		placeholders
	end

	def maintenance_reminder_placeholders(placeholders)
		maintenance_reminder_fields = [
			['{{status_page.maintenance.one_day_before_start_email}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.one_day_before_start_email'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.one_day_before_start_email'), 'status_page_maintenance_one_day_before_start_email'],
			['{{status_page.maintenance.one_hour_before_start_email}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.one_hour_before_start_email'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.one_hour_before_start_email'), 'status_page_maintenance_one_hour_before_start_email'],
			['{{status_page.maintenance.start_email}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.start_email'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.start_email'), 'status_page_maintenance_start_email'],
			['{{status_page.maintenance.end_email}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.end_email'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.end_email'), 'status_page_maintenance_end_email']
		]
		placeholders[:status_page_maintenance].concat(maintenance_reminder_fields)
	end

	def external_ticket_placeholders(placeholders)
		ticket_placeholders = [
			['{{ticket.id}}', I18n.t("custom_reports.ticket.field.display_id"), '', 'ticket_id'],
			['{{ticket.subject}}', I18n.t("custom_reports.ticket.field.subject"), '', 'ticket_subject'],
			['{{ticket.description}}', I18n.t("custom_reports.ticket.field.description"), '', 'ticket_description'],
			['{{ticket.url}}', I18n.t('dispatch.ticket_url'), I18n.t('dispatch.ticket_url_note'), 'ticket_url'],
			['{{ticket.public_url}}', I18n.t('dispatch.ticket_public_url'), I18n.t('dispatch.ticket_public_url_note'), 'ticket_public_url'],
			['{{ticket.due_by_time}}', I18n.t("custom_reports.ticket.field.due_by_time"), '', 'ticket_due_by_time'],
			['{{ticket.tags}}', I18n.t('dispatch.tags'), '', 'ticket_tags'],
			['{{ticket.group.name}}', I18n.t('dispatch.group_name'), '', 'ticket_group_name'],
			['{{ticket.agent.name}}', I18n.t('dispatch.agent_name'), '', 'ticket_agent_name'],
			['{{ticket.department}}', msp_content_change('dispatch.ticket_department'), '', 'ticket_department_name']
		]

		ticket_placeholders << ["{{ticket.workspace.id}}", I18n.t('admin.placeholders.workspace_id'), '', 'workspace_id'] if Workspace.multi_workspace_mode?

		placeholders.merge!(tickets: (placeholders[:tickets] || []).concat(ticket_placeholders))
	end

	def external_ticket_fields_placeholders(placeholders, include_nested_lookup_field = true)
		default_fields_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
		ticket_field_placeholders = [
			["{{ticket.status}}", default_fields_custom_label[:status] , '', 'ticket_status'],
			["{{ticket.priority}}", default_fields_custom_label[:priority] , '', 'ticket_priority'],
			["{{ticket.source}}", default_fields_custom_label[:source] , I18n.t('dispatch.ticket_source_note'), 'ticket_source'],
			["{{ticket.ticket_type}}", I18n.t("custom_reports.ticket.field.ticket_type"), '', 'ticket_type']
		]

		# Custom Field Placeholders
		external_ticket_custom_fields_placeholders('ticket', ticket_field_placeholders, include_nested_lookup_field)

		ticket_field_placeholders.concat([
			["{{ticket.urgency}}", default_fields_custom_label[:urgency], '', 'ticket_urgency'],
			["{{ticket.impact}}", default_fields_custom_label[:impact], '', 'ticket_impact']
		]) if current_account.urgency_impact_present?

		ticket_field_placeholders << construct_category_field_placeholders(:ticket) if current_account.features_included?(:default_category)

		placeholders.merge!(ticket_fields: (placeholders[:tickets_fields] || []).concat(ticket_field_placeholders))
	end

	def external_ticket_custom_fields_placeholders(association_name, ticket_field_placeholders, include_nested_lookup_field = true)
		@all_ticket_custom_fields ||= Workspace.current.all_ticket_custom_fields(exclude_archived: true)
		@all_ticket_custom_fields.each do |custom_field|
			next if !custom_field.is_a?(Helpdesk::TicketField)
			nested_vals = []
			if custom_field.nested_field?
				custom_field.nested_ticket_fields.each do |nested_field|
					name = nested_field.name[0..nested_field.name.rindex('_') - 1]
					nested_vals << ["{{#{association_name}.#{name}}}", nested_field.label, nested_field.label, "ticket_#{name}"]
				end
			end
			name = custom_field.name[0..custom_field.name.rindex('_') - 1]
			nested_vals << ["{{#{association_name}.#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: custom_field.label), custom_field.label, "ticket_#{custom_field.id}", { field_type: 'text' }] if custom_field.all_lookup_field? && include_nested_lookup_field
			ticket_field_placeholders << ["{{#{association_name}.#{name}}}", custom_field.label, custom_field.label, "ticket_#{name}", { nested: nested_vals }]
		end
	end

	def tokenize_liquid_expressions(json_data)
		# Sample Input - { "target":"ticket", "actions":[{ "name":"add_note", "body_html_add_note0":"{% if ticket.id == 1 %} {{ticket.id}} {% endif %}\n<p>{{ticket.requester.<span>cf_salary_field</span>}}<br></p>", "identity":"add_note0"}] }
		# Sample Output - ["if", "ticket.id", "==", "1", "ticket.id", "ticket.requester.cf_salary_field"]
		json_data.scan(/{{[^}]+}}|{%[^%]+%}/) # 1. Extract Liquid expressions - Result: ["{% if ticket.id == 1 %}", "{{ticket.id}}", "{{ticket.requester.<span>cf_salary_field</span>}}"]
						 .map { |expression| expression.gsub(%r{</?[^>]*>}, '') } # 2. Remove HTML tags - Result: ["{% if ticket.id == 1 %}", "{{ticket.id}}", "{{ticket.requester.cf_salary_field}}"]
						 .map { |expression| expression.gsub(/{{|}}|{%|%}/, '').strip } # 3. Remove Liquid-specific syntax {{ }} or {% %} - Result: ["if ticket.id == 1", "ticket.id", "ticket.requester.cf_salary_field"]
						 .map { |expression| expression.split(/\s+/) }.flatten # 4. Split by whitespace - Result: ["if", "ticket.id", "==", "1", "ticket.id", "ticket.requester.cf_salary_field"]
	end

	def extract_restricted_contact_fields(liquid_expression_tokens)
		private_contact_fields_placeholders = construct_private_contact_fields_placeholders
		restricted_fields = liquid_expression_tokens.uniq.select { |token| private_contact_fields_placeholders.include?(token) }

		return [] if restricted_fields.blank?

		Rails.logger.error "Restricted fields found: #{restricted_fields.join(', ')}"
		restricted_fields.uniq
	end

	def construct_private_contact_fields_placeholders
		fields = []
		private_contact_fields = Account.current.contact_form.private_contact_fields
		# append field names to the placeholder module (eg. 'ticket.requester' + '.cf_private_field' = 'ticket.requester.cf_private_field')
		RESTRICTED_PLACEHOLDER_MODULES_AND_SUBMODULES_MAPPING.each do |module_name, submodules|
			submodules.each do |submodule|
				private_contact_fields.each do |private_field|
					placeholder_field = "#{module_name}.#{submodule}.#{private_field.name}"
					fields << placeholder_field
					fields << "#{placeholder_field}_iso" if private_field.field_type == :custom_date
				end
			end
		end
		fields
	end

	def get_html_placeholders
	  HTML_PLACEHOLDERS.to_a
	end

	def get_field_placeholder(place_holder_text, is_date_field_placeholder)
		return place_holder_text unless Account.current.er_timezone_message? && is_date_field_placeholder
		I18n.t('js_translations.filter_component.placeholders.date_field_info')
	end

	def url_contact_view_placeholder
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('url_contact_view_placeholder')
	end

	def public_url_contact_view_placeholder
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('public_url_contact_view_placeholder')
	end

	def client_service_desk_name_placeholder
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('client_service_desk_name_placeholder')
	end
end
