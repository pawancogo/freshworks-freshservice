module Itil::EmailNotificationsHelper
	include ::FreshreleaseConfig
	include Itil::PlaceHoldersHelper

	EMAIL_APPROVAL_NOTIFICATION_TYPES = Set.new([
		Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVAL,
		Itil::EmailNotificationConstants::CAB_MEMBER_NOTIFICATION,
		Itil::EmailNotificationConstants::PIR_APPROVAL,
		Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL
	]).freeze

	def ticket_place_holders
		# For PIR share, show service desk and PIR placeholders
		return pir_share_placeholders if @email_notification&.token&.eql?(:pir_share)

		hr_data_management_supported = !Account.current.old_sandbox?
		restricted_placeholder_supportable_module = true
		placeholders = ticket_placeholders(false, hr_data_management_supported, restricted_placeholder_supportable_module)
		placeholders[:tickets] << sla_escalation_time if @email_notification && (@email_notification.token == :resolution_time_sla || 
                                      @email_notification.token == :first_response_sla)
		placeholders[:tickets] << sharer_name if @email_notification && @email_notification.token == :ticket_shared_cc
		placeholders[:tickets] << request_summary if @email_notification && (@email_notification.token.eql?(:new_ticket_created) && current_account.features_included?(:service_catalog))

		pir_approval_placeholders(placeholders) if @email_notification.token.eql?(:pir_approval)

		placeholders[:tickets].concat(approval_group_placeholders) if current_account.parallel_approvals? && include_approval_placeholders?

		placeholders[:attachments] = [['{{include_attachments}}', 'Include attachments', 'Include attachments', 'ticket_attachments']] unless @email_notification.token.eql?(:pir_approval)

		placeholders[:suggestions] = [['{{solution_url}}', 'Solution article suggestion', 'Solution article suggestion', 'solution_url']] if current_account.email_bot_enabled? && @email_notification.token.eql?(:new_ticket_created)
		if current_account.itsm_ticket_xla_policy?
			placeholders[:tickets] << [
				'{{ticket.xla_score}}', I18n.t('itil.email_notifications.placeholders.xla_score'), I18n.t('itil.email_notifications.placeholders.xla_score'), 'ticket_xla_score'
			]
			placeholders[:tickets] << [
				'{{ticket.xla_status}}', I18n.t('itil.email_notifications.placeholders.xla_status'), I18n.t('itil.email_notifications.placeholders.xla_status'), 'ticket_xla_status'
			]
		end
		placeholders
	end

	def request_summary 
		["{{ticket.request_summary}}", "Service Request Summary", "Service Request Summary", "request_summary"]
	end

	def sla_escalation_time
		["{{escalation_time}}", I18n.t("itil.email_notifications.placeholders.escalation_time"), I18n.t("itil.email_notifications.placeholders.escalation_time"), 'escalation_time']
	end

	def sharer_name
		["{{sharer_name}}", I18n.t("itil.email_notifications.placeholders.sharer_name"), I18n.t("itil.email_notifications.placeholders.sharer_name"), 'sharer_name']
	end

	def problem_place_holders
		place_holders = {
			:problems => [
				['{{problem.id}}',           I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('ticket.problem')),       I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('ticket.problem')),        'problem_id'],
		      	['{{problem.subject}}',          I18n.t("problem_fields.fields.subject"),          I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.problem')),        'problem_subject'],
		      	['{{problem.description}}',      I18n.t("problem_fields.fields.description"),        I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.problem')),         'problem_description'],
		      	['{{problem.url}}',          I18n.t("itil.problem.problem_url") ,            I18n.t('itil.email_notifications.placeholders.url_path', :module => I18n.t('ticket.problem')),         'problem_url']
			],
			:problem_fields => [
				['{{problem.status}}',         I18n.t("problem_fields.fields.status") ,          I18n.t('itil.email_notifications.placeholders.status', :module => I18n.t('ticket.problem')),         'problem_status'],
		      	['{{problem.impact}}',         I18n.t("problem_fields.fields.impact") ,          I18n.t('itil.email_notifications.placeholders.impact', :module => I18n.t('ticket.problem')),         'problem_impact'],
		      	['{{problem.priority}}',        I18n.t("problem_fields.fields.priority"),        I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('ticket.problem')),        'problem_priority'],
		      	['{{problem.dueby}}',      I18n.t("itil.problem.fields.due_by"),        I18n.t('itil.email_notifications.placeholders.due_by', :module => I18n.t('ticket.problem')),          'problem_due_by_time'],
		      	['{{problem.requester.name}}',     I18n.t("export_data.fields.requester_name"),        I18n.t('itil.email_notifications.placeholders.name_of_requester', :module => I18n.t('ticket.problem')),         'problem_requester_name'],
		      	['{{problem.requester.email}}',    I18n.t("export_data.fields.requester_email"),       I18n.t('itil.email_notifications.placeholders.requester_email'),         'problem_requester_email'],
		      	['{{problem.requester.location_name}}',    I18n.t("itil.email_notifications.placeholders.requester_location_name"),       I18n.t('itil.email_notifications.placeholders.requester_location_name'),         'problem_requester_location'],
		      	['{{problem.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.problem')),      I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.problems')),        'problem_agent_name'],
		      	['{{problem.department}}', msp_content_change('itil.problem.placeholder.problem_department'), msp_content_change('itil.problem.placeholder.problem_department_title'), 'problem_department_name'],
		      	['{{problem.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.problem')) , I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.problem')), 'problem_group']
			],
			:associated_incidents => [
				['{{incident.id}}', I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('itil.incident')),          'incident_id'],
	      		['{{incident.requester.name}}', I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('itil.incidents')),       'incident_requester_name'],
	      		['{{incident.subject}}', I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('itil.incidents')),       'incident_subject'],
	      		['{{incident.description}}',       I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('itil.incidents')),          'incident_description'],
	      		['{{incident.department}}',       I18n.t('itil.email_notifications.placeholders.department', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.department', :module => I18n.t('itil.incidents')),          'incident_department_name'],
	      		['{{incident.priority}}',      I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('itil.incidents')),         'incident_priority'],
	      		['{{incident.group.name}}',  I18n.t('itil.email_notifications.placeholders.group_name', :module => I18n.t('itil.incident')),  I18n.t('itil.email_notifications.placeholders.group_name', :module => I18n.t('itil.incidents')),         'incident_group_name'],
	      		['{{incident.url}}', I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('itil.incident')),  I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('itil.incidents')),        'incident_url']
			],
			:helpdesk => [
				['{{service_desk_name}}', I18n.t('account.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
			]
		}		
		place_holders[:problem_fields] << construct_category_field_placeholders(:problem) if current_account.features_included?(:default_category)

		if current_account.problem_sla_policy_enabled?
			place_holders[:problems] << sla_escalation_time if @email_notification.token == :problem_completion_sla_violation
		end

	    Workspace.current.problem_fields.visible.custom_fields.each do |custom_field|
	      name = custom_field.name[0..custom_field.name.rindex('_')-1]
	      place_holders[:problem_fields] << ["{{problem.#{name}}}", custom_field.translated_label, "#{custom_field.label} (Custom Field)", "problem_#{name}"] unless name == "type"
	    end
		place_holders[:problems] << add_workspace_placeholder('problem')
	    place_holders[:problems] << ['{{problem.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'problem_task_dependency_status']
	    place_holders[:associated_incidents].concat(itil_associated_incidents_placeholders) if current_account.urgency_impact_present?
	    place_holders
	end

	def change_place_holders
		renamed_change_fields = Itil::ChangeField.change_fields_custom_labels
		renamed_change_fields.each { |key, value| renamed_change_fields[key] = CGI.unescape_html(value) }
		customizable_label = Account.current.change_fields_rename?
		place_holders = {
			:changes => [
				['{{change.id}}',           I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('ticket.change')) ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('ticket.change')),        'change_id'],
		      	['{{change.subject}}',      I18n.t("problem_fields.fields.subject"),          I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.change')),        'change_subject'],
		      	['{{change.description}}',  I18n.t("problem_fields.fields.description"),      I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.change')),         'change_description'],
		      	['{{change.url}}',          I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('ticket.change')) ,            I18n.t('itil.email_notifications.placeholders.url_path', :module => I18n.t('ticket.change')),         'change_url']			],
			:change_fields => [
				['{{change.status}}',         renamed_change_fields[:status], renamed_field_placeholder(:status),         'change_status'],
	      		['{{change.impact}}',         renamed_change_fields[:impact], renamed_field_placeholder(:impact),         'change_impact'],
	      		['{{change.priority}}',       renamed_change_fields[:priority], renamed_field_placeholder(:priority),        'change_priority'],
	      		['{{change.risk}}',      renamed_field_placeholder(:risk), "#{I18n.t('ticket.changes')} #{(renamed_change_fields[:risk])}",          'change_risk'],
	      		['{{change.type}}',      customizable_label ? renamed_field_placeholder(:change_type) : I18n.t('itil.email_notifications.placeholders.type', module: I18n.t('ticket.change')), customizable_label ? "#{I18n.t('ticket.changes')} #{(renamed_change_fields[:change_type])}" : I18n.t('itil.email_notifications.placeholders.type', module: I18n.t('ticket.changes')),          'change_type'],
	      		['{{change.requester.name}}',      I18n.t("export_data.fields.requester_name"),        I18n.t('itil.email_notifications.placeholders.name_of_requester', :module => I18n.t('ticket.change')),         'change_requester_name'],
	      		['{{change.requester.email}}',    I18n.t("export_data.fields.requester_email"),       I18n.t('itil.email_notifications.placeholders.requester_email'),         'change_requester_email'],
	      		['{{change.requester.location_name}}',    I18n.t("itil.email_notifications.placeholders.requester_location_name"),       I18n.t('itil.email_notifications.placeholders.requester_location_name'),         'change_requester_location'],
	      		['{{change.agent.name}}',       I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.change')),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.changes')),        'change_agent_name'],
	      		['{{cab_selected_members}}',   I18n.t('itil.email_notifications.placeholders.cab_selected_members'), I18n.t('itil.email_notifications.placeholders.cab_selected_members'), 'cab_selected_members'],
	      		['{{approval.agent.name}}', I18n.t('itil.email_notifications.placeholders.approval_agent_name'), I18n.t('itil.email_notifications.placeholders.approval_agent_name'), 'approval_agent_name'],
	      		['{{approval.comments}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_APPROVAL_COMMENTS), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_APPROVAL_COMMENTS), 'approval_comments'],
	      		['{{approval.last_approver_name}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_LAST_APPROVER_NAME), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_LAST_APPROVER_NAME), 'last_approver_name'],
	      		['{{change.planned_start_date}}', renamed_change_fields[:planned_start_date], renamed_field_placeholder(:planned_start_date), 'planned_start_date'],
	      		['{{change.planned_end_date}}', renamed_change_fields[:planned_end_date], renamed_field_placeholder(:planned_end_date), 'planned_end_date'],
	      		['{{change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
	      		['{{change.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.change')) , I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.change')), 'change_group']
			],
			:planning_details => Itil::ChangeConstants.planning_details,
			:associated_incidents => [
				['{{incident.id}}', I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('itil.incident')),          'incident_id'],
	      		['{{incident.requester.name}}',  I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('itil.incidents')),       'incident_requester_name'],
	      		['{{incident.requester.email}}', I18n.t('itil.email_notifications.common.module_requester_email', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.common.module_requester_email', :module => I18n.t('itil.incidents')),       'incident_requester_email'],
	      		['{{incident.subject}}', I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('itil.incident')),   I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('itil.incidents')),       'incident_subject'],
	      		['{{incident.description}}',       I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('itil.incidents')),          'incident_description'],
	      		['{{incident.department}}',        I18n.t('itil.email_notifications.placeholders.department', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.department', :module => I18n.t('itil.incidents')),           'incident_department_name'],
	      		['{{incident.priority}}', I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('itil.incident')),       I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('itil.incidents')),        'incident_priority'],
	      		['{{incident.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name', :module => I18n.t('itil.incident')),  I18n.t('itil.email_notifications.placeholders.group_name', :module => I18n.t('itil.incidents')),       'incident_group_name'],
	      		['{{incident.url}}', I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('itil.incident')),  I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('itil.incidents')),       'incident_url'],	      		
			],
			:associated_problems => [
				['{{problem.id}}',           I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('ticket.problem')) ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('ticket.problem')),        'problem_id'],
	      		['{{problem.requester.name}}',     I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('ticket.problem')),   I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('ticket.problems')),         'problem_requester_name'],
	      		['{{problem.requester.email}}',    I18n.t('itil.email_notifications.common.module_requester_email', :module => I18n.t('ticket.problem')),   I18n.t('itil.email_notifications.common.module_requester_email', :module => I18n.t('ticket.problems')),         'problem_requester_email'],
	      		['{{problem.subject}}',           I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.problem')),      I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.problems')),         'problem_subject'],
	      		['{{problem.description}}',      I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.problem')),        I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.problems')),         'problem_description'],
	      		['{{problem.url}}',          I18n.t("itil.problem.problem_url") ,            I18n.t('itil.email_notifications.placeholders.url_path', :module => I18n.t('ticket.problem')),         'problem_url'],
	      		['{{problem.impact}}',          I18n.t('itil.email_notifications.placeholders.impact', :module => I18n.t('ticket.problem')) ,          I18n.t('itil.email_notifications.placeholders.impact', :module => I18n.t('ticket.problems')),         'problem_impact'],
	      		['{{problem.priority}}',         I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('ticket.problem')),         I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('ticket.problems')),        'problem_priority'],
	      		['{{problem.dueby}}',      I18n.t("itil.problem.fields.due_by"),        I18n.t('itil.email_notifications.placeholders.due_by', :module => I18n.t('ticket.problem')),          'problem_due_by_time'],
	      		['{{problem.owner.name}}',     I18n.t('itil.email_notifications.common.owner_name', :module => I18n.t('ticket.problem')),        I18n.t('itil.email_notifications.common.owner_name', :module => I18n.t('ticket.problems')),          'problem_owner_name'],
	      		['{{problem.department}}', msp_content_change('itil.problem.placeholder.problem_department'),  msp_content_change('itil.problem.placeholder.problem_department_title'), 'problem_department_name'],
				['{{problem.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.problem')) , I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.problem')), 'problem_group']      		
			],
			:helpdesk => [
				['{{service_desk_name}}', I18n.t('account.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'),         'helpdesk_name']
			]
		}
		if Account.current.change_sla_policy_enabled?
			place_holders[:changes].concat(due_by_change_placeholder)
			place_holders[:changes] << sla_escalation_time if @email_notification.token == :change_completion_sla_violation
		end
		place_holders[:change_fields] << construct_category_field_placeholders(:change) if current_account.features_included?(:default_category)
		place_holders[:changes] << ['{{change.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'change_task_dependency_status']

	    Workspace.current.change_fields.visible.custom_fields.each do |custom_field|
	      name = custom_field.name[0..custom_field.name.rindex('_')-1]
	      if custom_field.all_lookup_field?
	      	add_email_and_id_pl(name, custom_field, place_holders)
	      else
	      	place_holders[:change_fields] << ["{{change.#{name}}}", custom_field.translated_label, "#{custom_field.label} (Custom Field)", "change_#{name}", append_nested_fields('change', custom_field)] unless name == "type"
	      end
	    end
		place_holders[:changes] << add_workspace_placeholder('change')
		place_holders[:change_fields].concat(approval_group_placeholders) if current_account.parallel_approvals? && include_approval_placeholders?
	    place_holders[:associated_incidents].concat(itil_associated_incidents_placeholders) if current_account.urgency_impact_present?
	    place_holders
	end

	def append_nested_fields(mod, parent_field)
		return nil unless parent_field.nested_field?
		parent_field.nested_fields.each_with_object({ nested: [] }) do |custom_field, result|
			name = custom_field.name[0..custom_field.name.rindex('_') - 1]
			result[:nested] << ["{{#{mod}.#{name}}}", custom_field.translated_label, "#{custom_field.label} (Custom Field)", "#{mod}_#{name}"]
		end
	end
	def due_by_change_placeholder
		[['{{change.due_by_hrs}}', I18n.t("itil.email_notifications.placeholders.due_by_hrs"), I18n.t("itil.email_notifications.placeholders.due_by_hrs"), 'change_due_by_hrs'],
		['{{change.due_by_time}}', I18n.t("itil.email_notifications.placeholders.due_by_time"), I18n.t("itil.email_notifications.placeholders.due_by_time"), 'change_due_by_time']]
	end

	def add_email_and_id_pl(name, custom_field, place_holders)
		nested_vals = []
		nested_vals << ["{{change.#{name}_id}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: custom_field.translated_label), custom_field.label, "change_#{custom_field.id}"]
		nested_vals << ["{{change.#{name}_email}}", I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: custom_field.translated_label), custom_field.label, "change_#{custom_field.id}"] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(custom_field.data_source)
		place_holders[:change_fields] << ["{{change.#{name}}}", custom_field.translated_label, "#{custom_field.label} (Custom Field)", "change_#{name}", { nested: nested_vals }]
	end

	def release_place_holders
		renamed_change_fields = Itil::ChangeField.change_fields_custom_labels
		place_holders = {
			:releases => [
				['{{release.id}}', I18n.t('itil.email_notifications.common.module_id', module: I18n.t('ticket.release')), I18n.t('itil.email_notifications.placeholders.unique_id', module: I18n.t('ticket.release')), 'release_id'],
				['{{release.subject}}', I18n.t("problem_fields.fields.subject"), I18n.t('itil.email_notifications.placeholders.subject', module: I18n.t('ticket.release')), 'release_subject'],
				['{{release.description}}', I18n.t("problem_fields.fields.description"), I18n.t('itil.email_notifications.placeholders.description', module: I18n.t('ticket.release')), 'release_description'],
				['{{release.url}}', I18n.t('itil.email_notifications.placeholders.url', module: I18n.t('ticket.release')), I18n.t('itil.email_notifications.placeholders.url_path', module: I18n.t('ticket.release')), 'release_url'],
				['{{release.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'release_task_dependency_status']
			],
			:release_fields => [
				['{{release.status}}',        I18n.t("problem_fields.fields.status") ,          I18n.t('itil.email_notifications.placeholders.status', :module => I18n.t('ticket.release')),          'release_status'],
		      	['{{release.type}}',         I18n.t('release_fields.fields.release_type'),        I18n.t('itil.email_notifications.placeholders.type', :module => I18n.t('ticket.releases')),         'release_type'],
		      	['{{release.priority}}',         I18n.t('release_fields.fields.priority'),         I18n.t('itil.email_notifications.placeholders.priority', :module => I18n.t('ticket.releases')),        'release_priority'],
		      	['{{release.requester.name}}',     I18n.t("export_data.fields.requester_name"),        I18n.t('itil.email_notifications.placeholders.name_of_requester', :module => I18n.t('ticket.release')),         'release_requester_name'],
		      	['{{release.requester.email}}',   I18n.t("export_data.fields.requester_email"),      I18n.t("export_data.fields.requester_email"),         'release_requester_email'],
		      	['{{release.requester.location_name}}',   I18n.t("itil.email_notifications.placeholders.requester_location_name"),      I18n.t("itil.email_notifications.placeholders.requester_location_name"),         'release_requester_location_name'],
		      	['{{release.agent.name}}',        I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.release')),       I18n.t('itil.email_notifications.placeholders.agent_name', :module => I18n.t('ticket.releases')),        'release_agent_name'],
		      	['{{release.planned_start_date}}', I18n.t("custom_reports.changes.planned_start_date"), I18n.t('itil.email_notifications.placeholders.planned_start_date', :module => I18n.t('ticket.release')), 'release_planned_start_date'],
		      	['{{release.planned_end_date}}',  I18n.t("custom_reports.changes.planned_end_date"), I18n.t('itil.email_notifications.placeholders.planned_end_date', :module => I18n.t('ticket.release')), 'release_planned_end_date'],
		      	['{{release.department}}', msp_content_change('itil.release.placeholder.release_department'),  msp_content_change('itil.release.placeholder.release_department_title'), 'release_department_name'],
		      	['{{release.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.release')) , I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.release')), 'release_group']			

			],
			:associated_changes => [
				['{{change.id}}',          I18n.t('itil.email_notifications.common.module_id', :module => I18n.t('ticket.change')) ,       I18n.t('itil.email_notifications.placeholders.unique_id', :module => I18n.t('ticket.change')),        'change_id'],
				['{{change.subject}}',   I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.change')),      I18n.t('itil.email_notifications.placeholders.subject', :module => I18n.t('ticket.changes')),       'change_subject'],
				['{{change.description}}',      I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.change')),       I18n.t('itil.email_notifications.placeholders.description', :module => I18n.t('ticket.changes')),         'change_description'],
				['{{change.requester.name}}',      I18n.t('itil.email_notifications.common.module_requester_name', :module => I18n.t('ticket.change')),    I18n.t('itil.email_notifications.placeholders.name_of_requester', :module => I18n.t('ticket.change')),         'change_requester_name'],
	      		['{{change.requester.email}}',     I18n.t('itil.email_notifications.common.module_requester_email', :module => I18n.t('ticket.change')),  I18n.t("export_data.fields.requester_email"),          'change_requester_email'],
	      		['{{change.url}}',          I18n.t('itil.email_notifications.placeholders.url', :module => I18n.t('ticket.change')),  I18n.t('itil.email_notifications.placeholders.url_path', :module => I18n.t('ticket.change')),         'change_url'],
		      	['{{change.impact}}',        renamed_field_placeholder(:impact), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:impact]}",         'change_impact'],
		      	['{{change.priority}}',      renamed_field_placeholder(:priority), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:priority]}",        'change_priority'],
		      	['{{change.risk}}',      renamed_field_placeholder(:risk), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:risk]}",          'change_risk'],
		      	['{{change.type}}',      renamed_field_placeholder(:change_type), "#{I18n.t('ticket.changes')} #{renamed_change_fields[:change_type]}",          'change_type'],
		      	['{{change.owner.name}}',       I18n.t('itil.email_notifications.common.owner_name', :module => I18n.t('ticket.change')),        I18n.t('itil.email_notifications.common.owner_name', :module => I18n.t('ticket.changes')),          'change_owner_name'],
	      		['{{change.planned_start_date}}', renamed_change_fields[:planned_start_date], renamed_field_placeholder(:planned_start_date), 'change_planned_start_date'],
	      		['{{change.planned_end_date}}', renamed_change_fields[:planned_end_date], renamed_field_placeholder(:planned_end_date), 'change_planned_end_date'],
	      		['{{change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
	      		['{{change.group.name}}', I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.change')) , I18n.t('itil.email_notifications.placeholders.group_name',:module => I18n.t('ticket.change')), 'change_group']
			],
			:helpdesk => [
				['{{service_desk_name}}', I18n.t('account.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'), 'helpdesk_name']
			]
		}
		place_holders[:release_fields] << construct_category_field_placeholders(:release) if current_account.features_included?(:default_category)

	    Workspace.current.release_fields.visible.custom_fields.each do |custom_field|
	      name = custom_field.name[0..custom_field.name.rindex('_')-1]
	      place_holders[:release_fields] << ["{{release.#{name}}}", custom_field.translated_label, "#{custom_field.label} (Custom Field)", "release_#{name}"] unless name == "type"
	    end
		place_holders[:releases] << add_workspace_placeholder('release')
	    place_holders
	end

	def task_place_holders
		place_holders = task_common_placeholders
		place_holders[:tasks] << ['{{taskable.id}}', I18n.t('itil.email_notifications.placeholders.task.parent_id'), I18n.t('itil.email_notifications.tooltips.task.parent_id') , 'parent_id']
		place_holders[:tasks] << ['{{taskable.subject}}', I18n.t('itil.email_notifications.placeholders.task.parent_sub'), I18n.t('itil.email_notifications.tooltips.task.parent_sub'), 'parent_subject']
		place_holders[:tasks] << ['{{taskable.description}}', I18n.t('itil.email_notifications.placeholders.task.parent_desc'), I18n.t('itil.email_notifications.tooltips.task.parent_desc') , 'parent_description']
		place_holders[:tasks] << add_workspace_placeholder('task')
		place_holders[:task_fields] = [
			['{{task.start_date}}', I18n.t('itil.email_notifications.placeholders.task.start_date'), I18n.t('itil.email_notifications.tooltips.task.start_date'), 'task_start_date'],
			['{{task.due_date}}', I18n.t('itil.email_notifications.placeholders.task.due_date'), I18n.t('itil.email_notifications.tooltips.task.due_date'), 'task_due_date'],
			['{{task.group.name}}', I18n.t('itil.email_notifications.placeholders.task.group'), I18n.t('itil.email_notifications.tooltips.task.group'), 'task_group_name'],
			['{{task.user.name}}', I18n.t('itil.email_notifications.placeholders.task.creator'), I18n.t('itil.email_notifications.tooltips.task.creator'), 'task_user_name'],
			['{{task.agent.name}}', I18n.t('itil.email_notifications.placeholders.task.owner'), I18n.t('itil.email_notifications.tooltips.task.owner'), 'task_agent_name'],
			['{{task.status}}', I18n.t('itil.email_notifications.placeholders.task.status'), I18n.t('itil.email_notifications.tooltips.task.status'), 'task_status'],
			['{{task.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank'), 'task_stack_rank']
		]
		add_client_placeholders('task', place_holders)
		place_holders
	end

	def task_common_placeholders
		{
			:tasks => [
				['{{task.id}}', I18n.t('itil.email_notifications.placeholders.task.id'), I18n.t('itil.email_notifications.tooltips.task.id'), 'task_id'],
				['{{task.name}}', I18n.t('itil.email_notifications.placeholders.task.name'), I18n.t('itil.email_notifications.tooltips.task.name'), 'task_name'],
				['{{task.title}}', I18n.t('itil.email_notifications.placeholders.task.title'), I18n.t('itil.email_notifications.tooltips.task.title'), 'task_title'],
				['{{task.description}}', I18n.t('itil.email_notifications.placeholders.task.desc'), I18n.t('itil.email_notifications.tooltips.task.description'), 'task_description'],
				['{{task.url}}', I18n.t('itil.email_notifications.placeholders.task.url'), I18n.t('itil.email_notifications.tooltips.task.url'), 'task_url']
			],
			:helpdesk => [
				['{{service_desk_name}}', I18n.t('itil.email_notifications.placeholders.task.helpdesk'), I18n.t('itil.email_notifications.tooltips.task.helpdesk'), 'helpdesk_name']
			]
		}
	end

	def contract_place_holders
		placeholders = {
			:contracts => [
				['{{contract.contract_id}}',        I18n.t("cmdb.contract.id"),       						  I18n.t("itil.email_notifications.contract.id_tooltip"),        'contract_id'],
				['{{contract.name}}',           	I18n.t("cmdb.contract.name"),       					  I18n.t("itil.email_notifications.contract.name_tooltip"),        'contract_name'],
				['{{contract.description}}',        I18n.t("itil.email_notifications.contract.description"),  I18n.t("itil.email_notifications.contract.description_tooltip"),        'contract_description'],
				['{{contract.start_date}}',         I18n.t("itil.email_notifications.contract.start_date"),   I18n.t("itil.email_notifications.contract.start_date_tooltip"),        'contract_start_date'],
				['{{contract.end_date}}',           I18n.t("itil.email_notifications.contract.end_date"),     I18n.t("itil.email_notifications.contract.end_date_tooltip"),        'contract_end_date'],
			    ['{{contract.requester.name}}',     I18n.t("itil.email_notifications.contract.requester"),    I18n.t("itil.email_notifications.contract.requester_tooltip"),        'contract_requester_name'],
			    ['{{contract.url}}',                I18n.t("itil.email_notifications.contract.url"),          I18n.t("itil.email_notifications.contract.url_tooltip"),        'contract_url'],
			    ['{{contract.renewal_type}}', 		I18n.t("cmdb.contract.renewal_type"),	                  I18n.t("itil.email_notifications.contract.renewal_type_tooltip"), 'renewal_type' ]
			]
		}
		placeholders[:contracts] << add_workspace_placeholder('contracts')
		placeholders
	end

	def project_place_holders
		placeholders = {
			:projects => [
				['{{project.title}}',		I18n.t('itil.email_notifications.placeholders.project.title') ,	I18n.t('itil.email_notifications.tooltips.project.title')	,			'project_title'			],
				['{{project.description}}',	I18n.t('itil.email_notifications.placeholders.project.desc') ,I18n.t('itil.email_notifications.tooltips.project.desc'),	'project_description'	],
				['{{project.status}}',	I18n.t('itil.email_notifications.placeholders.project.status') ,	I18n.t('itil.email_notifications.tooltips.project.status')	,	'project_status'		],
				['{{project.priority}}', I18n.t('itil.email_notifications.placeholders.project.priority') ,	 I18n.t('itil.email_notifications.tooltips.project.priority')	,	'project_priority' 		],
				['{{project.user.name}}',I18n.t('itil.email_notifications.placeholders.project.requester')  ,I18n.t('itil.email_notifications.tooltips.project.requester'),	'project_requester_name'],
				['{{project.owner.name}}',I18n.t('itil.email_notifications.placeholders.project.owner')  ,	I18n.t('itil.email_notifications.tooltips.project.owner') ,	'project_owner_name'	],
				['{{project.url}}',	I18n.t('itil.email_notifications.placeholders.project.url')  ,	I18n.t('itil.email_notifications.tooltips.project.url'),		'project_url'			],
				['{{project.start_date}}',I18n.t('itil.email_notifications.placeholders.project.start_date')  , I18n.t('itil.email_notifications.tooltips.project.start_date') ,	'project_start_date'	],
				['{{project.end_date}}',I18n.t('itil.email_notifications.placeholders.project.end_date')  ,I18n.t('itil.email_notifications.tooltips.project.end_date')	,		'project_end_date'		]
			]
		}
	end

	# type can either be 'task' or 'project'
	def new_gen_pm_place_holders(type)
		place_holders = {}
		if freshrelease_enabled?
			if type.eql?('task')
				response = make_api(:project_task_placeholders, freshrelease_domain, {}, {})
				if response[:status] == 200
					place_holders[:fr_project_tasks] = process_fr_placeholders_response(response[:body], 'task')
					place_holders[:fr_project_task_parents] = process_fr_placeholders_response(response[:body], 'task.parent')
				end
			end

			response = make_api(:project_placeholders, freshrelease_domain, {}, {})
			if response[:status] == 200
				place_holders[:fr_projects] = process_fr_placeholders_response(response[:body], 'project')
			end
		end
		place_holders[:helpdesk] = [ ['{{service_desk_name}}', I18n.t('itil.email_notifications.placeholders.task.helpdesk'), I18n.t('itil.email_notifications.tooltips.task.helpdesk') , 'helpdesk_name'] ]
	 	place_holders
	end

	def purchase_order_place_holders
		placeholders = {
				purchase_orders: [
						['{{purchaseorder.name}}', I18n.t("itil.email_notifications.placeholders.purchase_order.name"), I18n.t("itil.email_notifications.tooltips.purchase_order.name"), 'name'],
						['{{purchaseorder.po_number}}', I18n.t("itil.email_notifications.placeholders.purchase_order.po_number"), I18n.t("itil.email_notifications.tooltips.purchase_order.po_number"), 'po_number'],
						['{{purchaseorder.expected_delivery_date}}', I18n.t("itil.email_notifications.placeholders.purchase_order.expected_delivery_date"), I18n.t("itil.email_notifications.tooltips.purchase_order.expected_delivery_date"), 'expected_delivery_date'],
						['{{purchaseorder.url}}', I18n.t("itil.email_notifications.placeholders.purchase_order.url"), I18n.t("itil.email_notifications.tooltips.purchase_order.url"), 'url'],
						['{{purchaseorder.po_owner}}', I18n.t("itil.email_notifications.placeholders.purchase_order.po_owner"), I18n.t("itil.email_notifications.tooltips.purchase_order.po_owner"), 'po_owner'],
						['{{purchaseorder.ordered_date}}', I18n.t("itil.email_notifications.placeholders.purchase_order.ordered_date"), I18n.t("itil.email_notifications.tooltips.purchase_order.ordered_date"), 'ordered_date'],
						['{{purchaseorder.vendor}}', I18n.t("itil.email_notifications.placeholders.purchase_order.vendor"), I18n.t("itil.email_notifications.tooltips.purchase_order.vendor"), 'vendor'],
						['{{purchaseorder.total_cost}}', I18n.t("itil.email_notifications.placeholders.purchase_order.total_cost"), I18n.t("itil.email_notifications.tooltips.purchase_order.total_cost"), 'total_cost'],
				],
				service_request: [
						['{{SR.agent.name}}', I18n.t("itil.email_notifications.placeholders.purchase_order.service_request.assignee"), I18n.t("itil.email_notifications.tooltips.purchase_order.service_request.assignee"), 'assignee'],
						['{{SR.id}}', I18n.t("itil.email_notifications.placeholders.purchase_order.service_request.id"), I18n.t("itil.email_notifications.tooltips.purchase_order.service_request.id"), 'id'],
						['{{SR.subject}}', I18n.t("itil.email_notifications.placeholders.purchase_order.service_request.name"), I18n.t("itil.email_notifications.tooltips.purchase_order.service_request.name"), 'name'],
						['{{SR.url}}', I18n.t("itil.email_notifications.placeholders.purchase_order.service_request.url"), I18n.t("itil.email_notifications.tooltips.purchase_order.service_request.url"), 'url']
				]
		}
		current_account.msp_enabled? ? placeholders[:purchase_orders].append(['{{purchaseorder.department}}', I18n.t("itil.email_notifications.placeholders.purchase_order.company"), I18n.t("itil.email_notifications.tooltips.purchase_order.company"), 'department']) : placeholders[:purchase_orders].append(['{{purchaseorder.department}}', I18n.t("itil.email_notifications.placeholders.purchase_order.department"), I18n.t("itil.email_notifications.tooltips.purchase_order.department"), 'department'])
		placeholders[:purchase_orders] << add_workspace_placeholder('purchase_orders')
		placeholders
	end

	def status_page_place_holders(token, type = nil)
		placeholders = {
			status_page: [
				['{{status_page.url}}', I18n.t('itil.email_notifications.placeholders.status_page.url'),  I18n.t('itil.email_notifications.tooltips.status_page.url'), 'status_page_url'],
				['{{status_page.name}}', I18n.t('itil.email_notifications.placeholders.status_page.name'),  I18n.t('itil.email_notifications.placeholders.status_page.name'), 'status_page_name'],
			],
			helpdesk: [
        ['{{service_desk_url}}', I18n.t('account.helpdesk_url'), I18n.t('itil.email_notifications.placeholders.helpdesk_url'), 'helpdesk_url']
      ]
		}

		placeholders[:status_page_incident] = [
			['{{status_page.incident.id}}', I18n.t('itil.email_notifications.placeholders.purchase_order.service_request.id'), I18n.t('itil.email_notifications.common.module_id', module: I18n.t('module_names.Incident')), 'status_page_incident_id'],
			['{{status_page.incident.title}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.title'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.title'), 'status_page_incident_title'],
			['{{status_page.incident.description}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.description'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.description'), 'status_page_incident_description'],
			['{{status_page.incident.url}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.url'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.url'), 'status_page_incident_url'],
			['{{status_page.incident.start_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.start_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.start_time'), 'status_page_incident_start_time'],
			['{{status_page.incident.impacted_services}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.impacted_services'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.impacted_services'), 'status_page_incident_impacted_services'],
			['{{status_page.incident.update_message}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_message'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.update_message'), 'status_page_incident_update_message'],
			['{{status_page.incident.update_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.update_time'), 'status_page_incident_update_time'],
			['{{status_page.incident.end_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.end_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.end_time'), 'status_page_incident_end_time'],
			['{{status_page.incident.impacted_services_formatted}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.impacted_services_formatted'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.impacted_services_formatted'), 'status_page_incident_impacted_services_formatted'],
			*([['{{status_page.incident.resolution_update}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.resolution_update'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.resolution_update'), 'status_page_incident_resolution_update']]),
			*([['{{status_page.incident.update_type}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_type'), I18n.t('itil.email_notifications.tooltips.status_page.incident.update_type'), 'status_page_incident_update_type']] if type == 'agent_template' && Account.current.itom_sp_asm?)
		] if token.to_s.include?('incident')

		placeholders[:status_page_maintenance] = [
			['{{status_page.maintenance.id}}', I18n.t('itil.email_notifications.placeholders.purchase_order.service_request.id') , I18n.t('itil.email_notifications.common.module_id', module: I18n.t('cmdb.contract.maintenance')), 'status_page_maintenance_id'],
			['{{status_page.maintenance.title}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.title'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.title'), 'status_page_maintenance_title'],
			['{{status_page.maintenance.description}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.description'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.description'), 'status_page_maintenance_description'],
			['{{status_page.maintenance.url}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.url'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.url'), 'status_page_maintenance_url'],
			['{{status_page.maintenance.start_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.start_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.start_time'), 'status_page_maintenance_start_time'],
			['{{status_page.maintenance.impacted_services}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.impacted_services'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.impacted_services'), 'status_page_maintenance_impacted_services'],
			['{{status_page.maintenance.update_message}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_message'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.update_message'), 'status_page_maintenance_update_message'],
			['{{status_page.maintenance.update_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.update_time'), 'status_page_maintenance_update_time'],
			['{{status_page.maintenance.end_time}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.end_time'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.end_time'), 'status_page_maintenance_end_time'],
			['{{status_page.maintenance.duration}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.duration'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.duration'), 'status_page_maintenance_duration'],
			['{{status_page.maintenance.remaining_period_before_maintenance_start}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.remaining_period_before_maintenance_start'), I18n.t('itil.email_notifications.placeholders.status_page.maintenance.remaining_period_before_maintenance_start'), 'status_page_maintenance_remaining_period_before_maintenance_start'],
			['{{status_page.maintenance.impacted_services_formatted}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.impacted_services_formatted'),  I18n.t('itil.email_notifications.tooltips.status_page.incident.impacted_services_formatted'), 'status_page_maintenance_impacted_services_formatted'],
			*([['{{status_page.maintenance.completion_update}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.completion_update'),  I18n.t('itil.email_notifications.tooltips.status_page.maintenance.completion_update'), 'status_page_maintenance_completion_update']]),
			*([['{{status_page.maintenance.autocomplete_email}}', I18n.t('itil.email_notifications.placeholders.status_page.maintenance.autocomplete_email'),  I18n.t('itil.email_notifications.tooltips.status_page.maintenance.autocomplete_email'), 'status_page_maintenance_autocomplete_email']] if type == 'agent_template'),
			*([['{{status_page.maintenance.update_type}}', I18n.t('itil.email_notifications.placeholders.status_page.incident.update_type'), I18n.t('itil.email_notifications.tooltips.status_page.incident.update_type'), 'status_page_maintenance_update_type']] if type == 'agent_template' && Account.current.itom_sp_asm?)
		] if token.to_s.include?('maintenance')

		if type == 'agent_template' && token.to_s.include?('incident')
			external_ticket_placeholders(placeholders)
			external_ticket_fields_placeholders(placeholders)
		end

		maintenance_reminder_placeholders(placeholders) if type == 'agent_template' && token.to_s.include?('maintenance')

		placeholders
	end

	def journey_place_holders
		placeholders = []
		basic_info_group = current_account.user_basic_info_field_group
		additional_info_group = current_account.user_additional_info_field_group
		placeholders = if @email_notification.stakeholder_notification?
			stakeholder_journey_placeholders(basic_info_group, additional_info_group)
		else
			journey_request_placeholders_with_user_fields(basic_info_group, additional_info_group)
		end
		placeholders[:helpdesk] = [[Itil::EmailNotificationConstants::SERVICE_DESK_NAME, I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_SERVICE_DESK_NAME), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_SERVICE_DESK_NAME_TOOLTIPS) , 'helpdesk_name']]
		placeholders
	end

	def stakeholder_journey_placeholders(basic_info_group, additional_info_group)
		if @email_notification.journey_approval_notification?
			placeholders = journey_approval_placeholders
			placeholders[:requester] = requester_user_field_group_info('request.journey', basic_info_group, additional_info_group)
			placeholders[:requested_for] = requested_for_user_field_group_info('request.journey.requested_for', basic_info_group, additional_info_group)
			add_requester_placeholders(placeholders, Itil::EmailNotificationConstants::JRN_APPROVAL_PLACEHOLDER, true)
		else
			placeholders = stakeholder_task_placeholders
			placeholders[:parent_journey_requester] = requester_user_field_group_info('task.journey', basic_info_group, additional_info_group)
			placeholders[:parent_journey_requested_for] = requested_for_user_field_group_info('task.journey.requested_for', basic_info_group, additional_info_group)
			add_requester_placeholders(placeholders, Itil::EmailNotificationConstants::JRN_TASK_PLACEHOLDER, true)
		end
		placeholders
	end

	def journey_request_placeholders_with_user_fields(basic_info_group, additional_info_group)
		placeholders = journey_request_placeholders
		placeholders[:requester] = requester_user_field_group_info('journey', basic_info_group, additional_info_group)
		placeholders[:requested_for] = requested_for_user_field_group_info('journey.requested_for', basic_info_group, additional_info_group)
		add_requester_placeholders(placeholders, Itil::EmailNotificationConstants::JRN_PLACEHOLDER, true)
		placeholders
	end

	def stakeholder_task_placeholders
		placeholders = task_common_placeholders
		placeholders[:tasks] << ['{{task.journey.id}}', I18n.t('itil.email_notifications.placeholders.task.parent_journey_id'), I18n.t('itil.email_notifications.tooltips.task.parent_journey_id'), 'task_parent_journey_id']
		placeholders[:tasks] << ['{{task.journey.title}}', I18n.t('itil.email_notifications.placeholders.task.parent_journey_subject'), I18n.t('itil.email_notifications.tooltips.task.parent_journey_subject'), 'task_parent_journey_subject']
		placeholders[:task_fields] = [
			['{{task.due_date}}', I18n.t('itil.email_notifications.placeholders.task.due_date'), I18n.t('itil.email_notifications.tooltips.task.due_date'), 'task_due_date'],
			['{{task.status}}', I18n.t('itil.email_notifications.placeholders.task.status'), I18n.t('itil.email_notifications.tooltips.task.status'), 'task_status'],
			['{{task.agent.name}}', I18n.t('itil.email_notifications.placeholders.task.owner'), I18n.t('itil.email_notifications.tooltips.task.owner'), 'task_owner_name'],
			['{{task.agent.email}}', I18n.t('itil.email_notifications.placeholders.task.owner_email'), I18n.t('itil.email_notifications.tooltips.task.owner_email'), 'task_owner_email']
		]
		placeholders
	end

	def journey_request_placeholders
		placeholders = {
			journey_request: [
				['{{journey.id}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_ID), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_ID), 'journey_request_id'],
				['{{journey.title}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_TITLE), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_TITLE), 'journey_request_title'],
				['{{journey.group.name}}', I18n.t('itil.email_notifications.placeholders.journey.group_name'), I18n.t('itil.email_notifications.placeholders.journey.group_name'), 'journey_group_name'],
				['{{journey.agent.name}}', I18n.t('itil.email_notifications.placeholders.journey.owner_name'), I18n.t('itil.email_notifications.placeholders.journey.owner_name'), 'journey_owner_name'],
				['{{journey.agent.email}}', I18n.t('itil.email_notifications.placeholders.journey.owner_email'), I18n.t('itil.email_notifications.placeholders.journey.owner_email'), 'journey_owner_email'],
				['{{journey.workspace}}', I18n.t('itil.email_notifications.placeholders.journey.workspace'), I18n.t('itil.email_notifications.placeholders.journey.workspace'), 'journey_workspace'],
				['{{journey.creation_date}}', I18n.t('itil.email_notifications.placeholders.journey.creation_date'), I18n.t('itil.email_notifications.placeholders.journey.creation_date'), 'journey_creation_date'],
				['{{journey.status}}', I18n.t('itil.email_notifications.placeholders.journey.status'), I18n.t('itil.email_notifications.placeholders.journey.status'), 'journey_status'],
			],
		}
		if @email_notification.requester_notification
			placeholders[:journey_request] << ['{{journey.support_portal_url}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), 'journey_url']
		elsif @email_notification.agent_notification
			placeholders[:journey_request] << ['{{journey.agent_portal_url}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), 'journey_url']
		end
		placeholders
	end

	def journey_approval_placeholders
		{
			approval: [
				['{{request.journey.id}}', I18n.t('itil.email_notifications.placeholders.task.parent_journey_id'), I18n.t('itil.email_notifications.tooltips.task.parent_journey_id'), 'task_parent_journey_id'],
				['{{request.journey.title}}', I18n.t('itil.email_notifications.placeholders.task.parent_journey_subject'), I18n.t('itil.email_notifications.tooltips.task.parent_journey_subject'), 'task_parent_journey_subject'],
				['{{request.id}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_ID), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_ID), 'request_id'],
				['{{request.title}}', I18n.t('itil.email_notifications.placeholders.journey.request_title'), I18n.t('itil.email_notifications.placeholders.journey.request_title'), 'request_title'],
				['{{request.url}}', I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), I18n.t(Itil::EmailNotificationConstants::PLACEHOLDER_I18N_JOURNEY_URL), 'request_url'],
				*add_approval_placeholders,
				*approval_group_placeholders
			],
		}
	end

	def oncall_scheduling_place_holders(token = nil)
    placeholders = {
      oncall_schedule: [
        ['{{oncall_schedule.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.name'), 'oncall_schedule_name'],
        *([['{{oncall_schedule.shift.modified_by}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.modified_by'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.modified_by'), 'oncall_schedule_modified_by']] if token.eql?(:ocs_shift_modification_notification)).to_a,
        *([['{{oncall_schedule.shift.agent.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.agent_name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.agent_name'), 'oncall_schedule_shift_agent_name']] if %i[ocs_shift_start_notification ocs_shift_override_notification ocs_ep_notification].include?(token)).to_a,
				*([['{{oncall_schedule.shift.roster_type}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.roster_type'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.roster_type'), 'oncall_schedule_shift_agent_roster_type']] if %i[ocs_shift_start_notification ocs_shift_override_notification ocs_ep_notification].include?(token)).to_a,
        *([['{{oncall_schedule.shift.override_agent.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.override_agent_name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.override_agent_name'), 'oncall_schedule_shift_override_agent_name']] if token.eql?(:ocs_shift_override_notification)).to_a,
        ['{{oncall_schedule.calendar_url}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.calendar_url'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.calendar_url'), 'oncall_schedule_calendar_url'],
        ['{{oncall_schedule.shift.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.name'), 'oncall_schedule_shift_name'],
        ['{{oncall_schedule.shift.start_time}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.start_time'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.start_time'), 'oncall_schedule_shift_start_time'],
        ['{{oncall_schedule.shift.end_time}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.end_time'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.end_time'), 'oncall_schedule_shift_end_time'],
        *([['{{oncall_schedule.workspace_name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.workspace_name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.workspace_name'),  'oncall_schedule_workspace_name']]).to_a
      ],
      agent_group:[
        ['{{oncall_schedule.agent_group.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.agent_group_name'),  I18n.t('itil.email_notifications.tooltips.oncall_schedule.agent_group_name'), 'oncall_schedule_agent_group_name']
      ],
      helpdesk: [
        ['{{service_desk_name}}', I18n.t('account.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'), 'helpdesk_name']
      ]
    }
    placeholders.merge!(oncall_scheduling_incident_place_holders(token)) if [:ocs_ep_stakeholder_notification, :ocs_escalation_notification, :ocs_incident_ack_notification, :ocs_ep_notification].include?(token)
    placeholders
  end

	 def oncall_scheduling_incident_place_holders(token)
	 	placeholders = {
	 		major_incident: [
	 			['{{incident.id}}', I18n.t('itil.email_notifications.common.module_id', module: I18n.t('itil.incident')), I18n.t('itil.email_notifications.placeholders.unique_id', module: I18n.t('itil.incident')), 'incident_id'],
	 			['{{incident.subject}}', I18n.t('itil.email_notifications.placeholders.subject', module: I18n.t('itil.incident')), I18n.t('itil.email_notifications.placeholders.subject', module: I18n.t('itil.incidents')), 'incident_subject'],
	 			['{{incident.priority}}', I18n.t('itil.email_notifications.placeholders.priority', module: I18n.t('itil.incident')), I18n.t('itil.email_notifications.placeholders.priority', module: I18n.t('itil.incidents')), 'incident_priority'],
	 			['{{incident.url}}', I18n.t('itil.email_notifications.placeholders.url', module: I18n.t('itil.incident')),  I18n.t('itil.email_notifications.placeholders.url', module: I18n.t('itil.incidents')), 'incident_url']
	 		]
	 	}

		escalation_placeholders = [
			['{{incident.escalated_by_agent.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.incident.escalated_by_agent.name'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.incident.escalated_by_agent.name'), 'oncall_schedule_incident_escalated_by_agent_name'],
			['{{incident.escalated_by_agent.email}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.incident.escalated_by_agent.email'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.incident.escalated_by_agent.email'), 'oncall_schedule_incident_escalated_by_agent_email'],
			['{{incident.acknowledged_by_agent.name}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.incident.acknowledged_by_agent.name'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.incident.acknowledged_by_agent.name'), 'oncall_schedule_incident_acknowledged_by_agent_name'],
			['{{incident.acknowledged_by_agent.email}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.incident.acknowledged_by_agent.email'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.incident.acknowledged_by_agent.email'), 'oncall_schedule_incident_acknowledged_by_agent_email']
		]

		escalation_level_placeholder = [['{{incident.escalation_level}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.incident.escalation_level'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.incident.escalation_level'), 'oncall_schedule_incident_escalation_level']]

		placeholders[:escalation_path] = (token == :ocs_ep_notification) ? escalation_level_placeholder : escalation_placeholders
		placeholders
	 end

	def class_color_code(item, lang, category)	 
		result = item.dynamic_notification_templates.detect {|d| d.language == DynamicNotificationTemplate::LANGUAGE_MAP_KEY.key(lang.to_sym) && d.email_notification_id == item.id && (d.category == category)} 
		class_name = result.nil? ? "unavailable".freeze : result.outdated ? "outdated".freeze : "".freeze
	end

	def hover_class_add(classname)
		hover_class_name = classname.eql?("unavailable") ? "ficon-plus".freeze : "ficon-pencil".freeze
	end

	def get_icon_link_class
		case @notification_type.to_sym
			when :ticket
				then :'icon-ticket'
			when :problem
				then :'icon-bug'
			when :change
				then :'icon-shield'
			when :release
				then :'icon-bolt'
			when :cmdb
				then :'icon-cube'
			when :task
				then :'icon-signup'
			when :contract
				then :"icon-contract"
			when :purchase_order
				then :"ficon-purchase_orders"
			when :project
				then :"ficon-project_mgmt"
		end
	end

	def get_link_name
		if @email_notification.reply_template? 
			CustomTranslate.by_strategy('itil.email_notifications.reply_templates')
		elsif @email_notification.asset_notification?
			I18n.t('itil.email_notifications.asset_notification')
		elsif @email_notification.contract_notification?
			I18n.t('itil.email_notifications.contract_notification')
		elsif @email_notification.fr_project_notification?
			I18n.t('itil.email_notifications.project_notification')
		elsif @type == 'cc_notifications'
			CustomTranslate.by_strategy('itil.email_notifications.cc_notification')
		elsif @type=="agent_template"
			agent_notification_header
		elsif @type=="requester_template"
			user_notification_header
		end
	end

	def user_notification_header
		if @notification_type.eql?('status_page')
			CustomTranslate.by_strategy('itil.email_notifications.subscriber_requester_notification')
		elsif @notification_type.eql?('journey')
			CustomTranslate.by_strategy('itil.email_notifications.initiator_notification')
		else
			CustomTranslate.by_strategy('itil.email_notifications.user_notification')
		end
	end

	def agent_notification_header
		if @notification_type.eql?('status_page') && Account.current.itom_sp_asm?
			CustomTranslate.by_strategy('itil.email_notifications.agent_stakeholder_notification')
		else
			CustomTranslate.by_strategy('itil.email_notifications.agent_notification')
		end
	end

	def get_requester_content(email_notification_id, language_to_template_map,language)
		content = language_to_template_map[DynamicNotificationTemplate::LANGUAGE_MAP[language.to_sym]]
		return content[DynamicNotificationTemplate::CATEGORIES[:requester]].first if content.present? && content[DynamicNotificationTemplate::CATEGORIES[:requester]].present?

	 	DynamicNotificationTemplate.new({
			:language => DynamicNotificationTemplate::LANGUAGE_MAP[language.to_sym], 
			:category => DynamicNotificationTemplate::CATEGORIES[:requester], 
			:email_notification_id => email_notification_id, 
			:active => true
			}) 
	end

	def get_agent_content(email_notification_id, language_to_template_map,language)
		content = language_to_template_map[DynamicNotificationTemplate::LANGUAGE_MAP[language.to_sym]]
		return content[DynamicNotificationTemplate::CATEGORIES[:agent]].first if content.present? && content[DynamicNotificationTemplate::CATEGORIES[:agent]].present?

		DynamicNotificationTemplate.new({
			:language => DynamicNotificationTemplate::LANGUAGE_MAP[language.to_sym] , 
			:category => DynamicNotificationTemplate::CATEGORIES[:agent], 
			:email_notification_id => email_notification_id,
			:active => true
			}) 	
	end
    
	def get_agent_options
		Workspace.current.agents.collect { |au| [au.user.id, au.user.name] }
	end

	def reminder_notification?
		Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE.values.include?(@email_notification.notification_type)
	end

	def email_approval?(notification_type)
		EMAIL_APPROVAL_NOTIFICATION_TYPES.include?(notification_type)
	end

	def add_workspace_placeholder(module_name)
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('workspace_placeholders', module_name)
	end

	def process_fr_placeholders_response(response, prefix)
		return [] if response["placeholders"].blank?
		blacklisted_names = %w(event_performing_user_name event_performing_user_email progress)
		blacklisted_types = %w(multi_select_checkbox)
		response["placeholders"].each_with_object([]) do |field, output|
			next if blacklisted_names.include?(field['name']) || blacklisted_types.include?(field['type'])
			final_prefix = field["default"].to_s.eql?("true") ? prefix : "#{prefix}.custom_fields"
			placeholder_key = "{{#{final_prefix}.#{field['name']}}}"
			output << [placeholder_key, field['label'], field['label'], placeholder_key.gsub('.', '_')]
		end
	end

	def asset_expiry_notify_before_choices
		[
		  [I18n.t("itil.email_notifications.number_of_days", days_before: 30), 43200],
		  [I18n.t("itil.email_notifications.number_of_days", days_before: 60), 86400],
		  [I18n.t("itil.email_notifications.number_of_days", days_before: 90), 129600]
		]
	end

	def pir_placeholders
		[
			['{{postincidentreport.id}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.id')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.id')}", 'pir_id'],
			['{{postincidentreport.title}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.title')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.title')}", 'pir_title'],
			['{{postincidentreport.url}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.url')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.url')}", 'pir_url'],
			['{{postincidentreport.created_at}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.created_at')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.created_at')}", 'pir_created_at'],
			['{{postincidentreport.created_by}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.created_by')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.created_by')}", 'pir_created_by']
		]
	end

	def pir_approval_placeholders(placeholders)
		placeholders[:tickets].concat([
			['{{ticket.associated_service_names}}', "#{I18n.t('itil.tab_section.impacted_services')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.impacted_services')}", 'ticket_impacted_services'],
			['{{ticket.acknowledged_by.name}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.responder')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.responder')}", 'ticket_responder']
		])

		primary_alert_placeholders(placeholders) if !Account.current.is_sandbox? && Account.current.alert_management_enabled?

		# Copy :alert content to :primary_alert and remove :alert
		if placeholders[:alert]
			placeholders[:primary_alert] = placeholders[:alert]
			placeholders.delete(:alert)
		end

		# Add PIR-specific placeholders section
		placeholders[:post_incident_report] = pir_placeholders
	end

	def pir_share_placeholders
		return {} unless Account.current.features_included?(:major_incident) && Workspace.current.non_global_it_like_template?

		{
			helpdesk: [
				['{{service_desk_name}}', I18n.t('account.helpdesk_name'), I18n.t('itil.email_notifications.placeholders.helpdesk_name'), 'helpdesk_name']
			],
			post_incident_report: pir_placeholders + [
				['{{postincidentreport.major_incident_id}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.major_incident_id')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.major_incident_id')}", 'pir_major_incident_id'],
				['{{postincidentreport.published_at}}', "#{I18n.t('itil.email_notifications.placeholders.post_incident_report.published_at')}", "#{I18n.t('itil.email_notifications.tooltips.post_incident_report.published_at')}", 'pir_published_at']
			]
		}
	end

	def approval_group_placeholders
		[
			['{{approval.approval_group_name}}', "#{I18n.t('itil.email_notifications.placeholders.approval_group_name')}", "#{I18n.t('itil.email_notifications.placeholders.approval_group_name')}", 'approval_group_name'],
			['{{approval.approval_group_status}}', "#{I18n.t('itil.email_notifications.placeholders.approval_group_status')}", "#{I18n.t('itil.email_notifications.placeholders.approval_group_status')}", 'approval_group_status']
		]
	end

	def include_approval_placeholders?
		[Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVAL, Itil::EmailNotificationConstants::CAB_MEMBER_NOTIFICATION, Itil::EmailNotificationConstants::PIR_APPROVAL].include?(@email_notification.notification_type)
	end

	def build_tab_items
		WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
	end
end
