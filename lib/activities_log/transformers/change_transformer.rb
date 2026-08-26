# frozen_string_literal: true

class ActivitiesLog::Transformers::ChangeTransformer < ActivitiesLog::Transformers::ActivityTransformer

	MODULES = {
		"associated_ticket" => :ticket,
		"change_caused_incident" => :incident,
		"problem" => :problem,
		"release" => :release,
		"change" => :change,
		"project" => :project
	}.freeze

	include ActivitiesLog::Transformers::ActivityTransformerHelper
	include ActivitiesLog::Transformers::Modules::Task
	include ActivitiesLog::Transformers::Modules::Timesheet
	include ActivitiesLog::Transformers::Modules::ChangeApproval
	include DateTimeFormatter

	def transform
		start_token = @response["links"].blank? ? "" : extract_start_token(@response["links"][0]["href"])
		@response = @response["data"]

    Rails.logger.info "[ACTIVITIES] #{@response}"
		parsed_activities = []
		@response.each do |activity|
			newrelic_begin_rescue {
				activity.deep_symbolize_keys!
				if activity[:actor][:type].to_i == USER_TYPE
					result = change(activity)
					next if result[:content].blank?
					result[:actor] = { id: activity[:actor][:id].to_i, name: activity[:content][:actor_name] }
					result[:actor].merge!(original_id: activity[:actor][:original_user_id].to_i, original_name: activity[:actor][:original_user_name]) if activity[:actor][:original_user_id]
					result[:agent_assumed] = true if activity[:actor][:original_user_id].to_i != 0
					result[:content] = result[:content] if result[:content]
					result[:sub_contents] = result[:sub_contents] if result[:sub_contents]
					result[:created_at] = get_current_date(activity)
					parsed_activities.push(result)
				else
					result = system_changes(activity)
					next if result[:content].blank?
					result[:actor] = { id: activity[:actor][:id].to_i, name: activity[:content][:actor_name] }
					result[:content] = result[:content] if result[:content]
					result[:sub_contents] = result[:sub_contents] if result[:sub_contents]
					result[:system_executed] = true
					result[:created_at] = get_current_date(activity)

					loop_changes = activity.dig(:content, :system_changes, :loop_changes)
					subflow_changes = activity.dig(:content, :system_changes, :subflow_changes).present?

					process_subflow_executions(result, activity) if Account.current.er_subflows? && subflow_changes && loop_changes.blank?
    			process_loop_block_executions(result, activity) if Account.current.er_wf_loop_node? && loop_changes.present?
					parsed_activities.push(result)
				end
			}
		end

		append_start_token_to_parsed_activities(parsed_activities, start_token)

		parsed_activities
	end

	def get_current_date(activity)
		created_on = Time.zone.at(activity[:timestamp] / 1000.0)
		@params_obj[:api_v2] ? created_on.utc : formated_date(created_on, { include_year: true })
	end

	def system_changes(activity)
		transformed_data = {}
		transformed_objects = []

		content = get_system_workflow_content activity

		activity_object_changes = activity[:content][:system_changes][:changes]
		if activity.dig(:content, :system_changes, :webhook_v2_properties).present?
			system_activity = {}
			return generate_webhook_v2_activity(activity, system_activity)
		end
		activity_object_changes.each do |key, value|
      if subflow_or_loop_content?(key)
        transformed_objects.push(value)
        next
      end
		case key.to_sym
        when :send_email_to
          activity_object_changes[key].each.with_index(1) do |email_change, action_number|
            Workflow::BaseSendEmailTransformer.email_options.each do |email_type|
              email_data = email_type.eql?(:email_to) ? email_change : email_change.fetch(email_type, {})
              parse_send_email_activity(email_data, transformed_objects, email_type)
            end
            transformed_objects.push("") if action_number != activity_object_changes[key].length # TODO: See if we have some helper method to add line break similar to bold, sentence etc.
          end
			when :send_approval_mail
				next if activity_object_changes[key].empty?
				raw_members = activity_object_changes[key].select { |member| member[:id].present? }
				members = raw_members.map { |member| generate_link({ type: :user, id: member[:id], name: member[:name] }) }.join(', ')
				transformed_objects << I18n.t("change_activities.system_changes.send_approval_mail",  members: members )
				approval_type = activity_object_changes[key].last[:approval_type]
				transformed_objects << I18n.t('common_activities.system_changes.approval_type',  approval_type: I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[approval_type]}") ) if approval_type.present?
			when :send_approval_mail_to_group
				transformed_objects << transform_send_approval_mail_to_group(activity_object_changes[key])
			when :custom_fields
				populate_custom_fields_system_activity transformed_objects, activity_object_changes, key
			when :item_category_name, :sub_category_name, :category_name
				populate_category_system_activity transformed_objects, activity_object_changes, key
			when :risk, :priority, :impact
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: activity_object_changes[key][:name])
			when :approval_status
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: default_field_label(key), content: translate_approval_status(activity_object_changes[key][:id].to_i))
			when :system_cancelled_approvals
				users = activity_object_changes[key].each_with_object([]) do |approval, user_array|
					user_array << generate_link( type: :user, name: approval[:member_name].last, id: approval[:member_id].last )
				end
				transformed_objects << I18n.t('change_activities.approval.cancelled',  link: users.join(', ') )
			when :change_type, :status
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: custom_label(activity_object_changes[key][:name]))
			when :group
				populate_group_system_activity transformed_objects, activity_object_changes, key
			when :workspace
				transformed_objects << I18n.t("common_activities.workspace_name", content: value[:name])
			when :assigned_to_agent
				populate_agent_system_activity transformed_objects, activity_object_changes, key
			when :set_requester
				md = "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize
				label = md.fetch('translate_requester_text', 'module_names.Requester')
				plabel = md.fetch('translate_requester_text', 'module_names.Requesters')
				activity_object_changes[key].each do |data|
					st = data[:status]
					if st
						ln = generate_link({type: :user, id: data[:id], name: data[:name]})
						transformed_objects.push(I18n.t('ticket_activities.set_requester', label: label, content: ln))
					else
						if data[:reason] == 'invalid_config'
							transformed_objects.push(I18n.t('ticket_activities.set_requester_invalid_config', label: label, plabel: plabel))
						else
							transformed_objects.push(I18n.t('ticket_activities.set_requester_user_not_found', label: label))
						end
					end
				end
			when :department
				populate_department_system_activity transformed_objects, activity_object_changes, key
			when :trigger_webhook
				transformed_objects << I18n.t("common_activities.system_changes.trigger_webhook")
			when :planned_start_date, :planned_end_date
				formatted_date = account_format_date_in_user_time_zone(value, { include_year: true })
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: bold_tag(formatted_date))
			when :planned_effort
				transformed_objects << I18n.t("change_activities.planned_effort",  content: bold_tag(value) )
			when :add_task
				activity_object_changes[key].each do |task|
				  transformed_objects.concat(system_task_transformer(activity, task, key))
				end
      when :subflow_data_mismatch
        transformed_objects.push(I18n.t('common_activities.system.subflow_data_mismatch', expected: value[:args][:expected], type: value[:args][:type], key: value[:args][:key], result: value[:args][:result]))
      when :loop_invalid_collection
        transformed_objects.push(I18n.t('common_activities.system.loop_invalid_collection', node: value[:args]))
			when :update_task
			  transformed_objects.concat(system_task_transformer(activity, activity_object_changes[key], key))
			when :add_note
				populate_notes_system_activity transformed_objects, activity_object_changes, key
			when :description
				transformed_objects << I18n.t('common_activities.custom_text_fields', field_name: key.to_s.titleize)
			when :status
				transformed_objects << I18n.t("common_activities.status",  content: activity_object_changes[key][:name] )
			when :send_email_to_agent, :send_email_to_group, :send_email_to_requester			
				collection = activity_object_changes[key].map do |property| 
					generate_link({ type: (key == :send_email_to_group ? :group : :user ), id: property[:id], name: property[:name] })
				end
				transformed_objects << I18n.t("common_activities.system_changes.#{key}",  collection: collection.join(', ') )
			when :workflow_approval_failed
				transformed_objects << I18n.t("change_activities.system_changes.approval_failure_log", rule_name: activity[:content][:system_changes][:name]).html_safe
			when :workflow_approval_group_failed
				transformed_objects << transform_workflow_approval_failed_activity(activity_object_changes[key])
			when :fr_project_added
				data = activity_object_changes[key].first
				fr_link = generate_link({
					type: :freshrelease,
					name: data[:name],
					url: data[:url]
				})
				transformed_objects << I18n.t("freshrelease.project_create_success", act_on_type: data[:act_on_type], fr_link: fr_link)
			when :fr_project_generic_error
				transformed_objects << I18n.t("freshrelease.project_create_generic_error", act_on_type: activity_object_changes[key].first[:act_on_type])
			when :fr_project_name_error
				data = activity_object_changes[key].first
				transformed_objects << I18n.t("freshrelease.project_create_name_error", act_on_type: data[:act_on_type], name: data[:name])
			when :fr_project_template_not_found
				data = activity_object_changes[key].first
				transformed_objects << I18n.t("freshrelease.project_create_template_not_found_error", act_on_type: data[:act_on_type])
			when :fr_issue_added
				data = activity_object_changes[key].first
				fr_link = generate_link({
					type: :freshrelease,
					name: data[:name],
					url: data[:url]
				})
				transformed_objects << I18n.t("freshrelease.task_create_success", act_on_type: data[:act_on_type], fr_link: fr_link)
			when :fr_issue_generic_error
				transformed_objects << I18n.t("freshrelease.task_create_generic_error", act_on_type: activity_object_changes[key].first[:act_on_type])
			when :orchestration
				status = value[:status] ? "success" : "failure"
				transformed_objects <<  I18n.t("ticket_activities.system.orchestration_#{status}", app_name: value[:app_name], app_action: value[:app_action])
			when :webrequest, :timer
				status = value[:status] ? "success" : "failure"
        activity_key = "ticket_activities.system.#{key}_#{status}"
        node_name = formated_date(value[:node_name].in_time_zone(User.current.time_zone), {include_year: true}) if key == :timer
				transformed_objects << ((key == :timer) ? I18n.t(activity_key, node_name: node_name, reason: value[:reason]) : I18n.t(activity_key, node_name: value[:node_name]))
			when :expression
				transformed_objects.concat(transform_exp_activities(value))
			when :workspace_id
				transformed_objects << I18n.t("common_activities.move_change_ws",  content: activity_object_changes[key].last )
			when :sla_policy
				transformed_objects << activity_changes(activity_object_changes, key, 'change_sla_policy', 'change_activities.sla_execution')
			when :due_by
				transformed_objects << due_by_activities(activity_object_changes, key)
			when :business_calendar
				transformed_objects << activity_changes(activity_object_changes, key, 'business_hour', 'change_activities.bh_execution')
			when :add_watcher
				populate_system_subscription_activity(transformed_objects, activity_object_changes, key)
			when :update_approval_chain_config
				msg = transform_update_approval_chain_config(activity_object_changes[key].first)
				transformed_objects.push(msg)
			when :change_risk_policy
				title, sub_content = populate_change_risk_policy(activity_object_changes[key])
				if title.present?
					content = title
					transformed_objects.concat(sub_content)
				end
			end
		end
		populate_workflow_activity transformed_objects, activity
		transformed_data[:content] = content
		transformed_data[:sub_contents] = transformed_objects
		transformed_data
	end

	def change(activity)
		transformed_data = {}
		transformed_objects = []

		activity_object_changes = activity[:content][:changes]

		case activity[:action].to_sym
		when :change_create
			transformed_objects << generate_change_create_activity(activity)
			transformed_changes = generate_change_update_activity(activity)
			transformed_objects << transformed_changes[:content] unless transformed_changes[:content].blank?
			sub_contents = []
			# in change create custom fields should come as sub activity
			sub_contents << transformed_changes[:custom_fields] unless transformed_changes[:custom_fields].blank?
			sub_contents << transformed_changes[:modified_fields] unless transformed_changes[:modified_fields].blank?
			transformed_data[:sub_contents] = sub_contents
		when :change_update
			transformed_changes = generate_change_update_activity(activity)
			# in change update custom fields should come as separate activity
			transformed_objects << transformed_changes[:content] unless transformed_changes[:content].blank?
			transformed_objects << transformed_changes[:custom_fields] unless transformed_changes[:custom_fields].blank?
			transformed_objects << transformed_changes[:modified_fields] unless transformed_changes[:modified_fields].blank?
			transformed_data[:sub_contents] = Array(transformed_changes[:sub_contents]) if Account.current.itsm_change_risk_mgmt? && transformed_changes[:sub_contents].present?

		when :task_create, :task_update
			task_content = task_transformer(activity)
      transformed_objects << task_content[:content]
      transformed_data[:sub_contents] = task_content[:sub_content] if task_content[:sub_content].presence
    when :task_delete, :task_destroy
    	transformed_objects << task_transformer(activity)
		when :itil_note_create, :itil_note_delete, :itil_note_update
			to_emails = []
			# changes are empty in api note creation so additional check
			activity_object_changes[:to_emails].last.each { |email| to_emails << parse_email(email)[:email] } if activity[:action].eql?("itil_note_create") && !activity_object_changes.nil? && activity_object_changes.key?(:to_emails)
			activity[:action] = "itil_note_delete" if activity[:action].eql?("itil_note_update") && activity.dig(:content,:changes,:deleted,1)
			transformed_objects << I18n.t("common_activities.note.#{activity[:action]}",  to_emails: (I18n.t("common_activities.note.to_emails", to_emails: to_emails.join(', ')) unless to_emails.empty?) )
		when :approval_create
			return {} if show_parallel_approval_activities?(activity[:content][:misc_changes])

			transformed_objects << change_approval_transformer(activity)
		when :approval_update
			transformed_objects << change_approval_transformer(activity) if activity.dig(:content, :changes, :update_through_workflow).blank?
		when :approval_set_create, :approval_set_update, :approval_chain_update
			action_words = activity[:action].split('_')
			operation = action_words.delete_at(-1)
			method_name = action_words.join('_')
			return send(method_name, operation, activity)

		when :timesheet_delete, :timesheet_update, :timesheet_create, :timesheet_destroy
			transform_timesheets_content(activity, transformed_objects, transformed_data)
		end

		if activity[:content][:tasks_dependency_type].present? && activity[:content][:tasks_dependency_mode].present?
			if activity[:content][:tasks_dependency_type].eql?(Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency])
				transformed_objects << I18n.t('activities_log.task.no_dependency')
			else
				transformed_objects << I18n.t('activities_log.task.finish_to_start_dependency')
				transformed_data[:sub_contents] = activity[:content][:tasks_dependency_mode].eql?(Itil::ItTaskDependency::DEPENDENCY_MODES[:default_finish_to_start]) ? [I18n.t('activities_log.task.finish_to_start_default_mode')] : [I18n.t('activities_log.task.finish_to_start_completed_mode')]
			end
		end

		transformed_data[:content] = transformed_objects.join(', ')
		transformed_data
	end

	def generate_change_create_activity(activity)
		activity_object_changes = activity[:content][:changes]
		transformed_text = I18n.t("change_activities.change_create",  id: activity[:object][:id], type_of_action: activity_object_changes.key?(:import_id) ? I18n.t("common_activities.imported") : I18n.t("common_activities.created") )
		return transformed_text if (requester_id = activity_object_changes.dig(:requester_id, 1)).nil? || activity[:actor][:id].eql?(requester_id)
		transformed_text << I18n.t("change_activities.created_on_behalf",  link: generate_link({ type: :user, id: activity_object_changes[:requester_id].last, name: activity_object_changes[:requester_name].last }) )
	end

	def generate_change_update_activity(activity)
		transformed_data = {}
		transformed_objects = []

		activity_object_changes = activity[:content][:changes]
		if activity_object_changes.key?(:workspace_name) && Workspace.multi_workspace_mode?
			content = activity_object_changes[:workspace_name].is_a?(Array) ? activity_object_changes[:workspace_name].last : activity_object_changes[:workspace_name]
      translation_string = activity[:name].eql?('change_create') ? 'workspace_name' : 'move_change_ws'
			transformed_objects << I18n.t("common_activities.#{translation_string}",  content: content )
		end
		activity_object_changes.each do |key, value|
			content = activity_object_changes[key].is_a?(Array) ? activity_object_changes[key].last : activity_object_changes[key]
			case key
			when :attachments
				transformed_objects << populate_attachment_activity(value.with_indifferent_access)
			when :maintenance_window_name
				window_data = I18n.t("change_activities.maintenance_window_name", maintenance_window: renamed_label(:change_window) , content: content )
				if !content.eql?(NONE) && activity_object_changes[:planned_start_date].present?
					start_date = account_format_date_in_user_time_zone(activity_object_changes[:planned_start_date].last)
					end_date = account_format_date_in_user_time_zone(activity_object_changes[:planned_end_date].last)
					window_data.concat(I18n.t("change_activities.update_planned_start_end_date", planned_start_date: renamed_label(:planned_start_date), start_date: start_date, planned_end_date: renamed_label(:planned_end_date), end_date: end_date))
				end
				transformed_objects << window_data
			when :planned_effort
				transformed_objects << I18n.t("change_activities.planned_effort",  content: (content || I18n.t('none').downcase) )
			when :item_category, :sub_category, :category
				transformed_objects << I18n.t("common_activities.#{key}",  content: custom_label(content || NONE) )
			when :risk_name,  :impact_name, :priority_name
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: Itil::ChangeConstants.safe_send(key, activity[:content][:changes][key.to_s.gsub('_name', '').to_sym].last))
			when  :status_name
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: custom_label(Itil::Status.fetch_itil_statuses(Account.current, "change".freeze, nil).to_h.key(activity[:content][:changes][:status].last)))
			when :change_type_name
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: custom_label(content))
			when :owner_name, :group_name
				populate_owner_group_activity transformed_objects, activity_object_changes, content, key
			when :department_name
				populate_department_activity transformed_objects, activity_object_changes, content
			when :deleted
				if content == true
					transformed_objects << I18n.t("change_activities.deleted")
				else
					transformed_objects << I18n.t("change_activities.restored")
				end
			when :attached, :detached
				populate_attach_detach_activity transformed_objects, content, key, MODULES
			when :freshrelease_properties
				fr_item_link = generate_link({
					type: :freshrelease,
					name: CGI.escapeHTML(value[:name]),
					url: value[:url],
				})
				if value[:action] == "attached"
					transformed_objects << ( value[:fr_item_type].eql?('issue') ? I18n.t('change_activities.associated_freshrelease_task', module_link: fr_item_link) :
						I18n.t('change_activities.associated_freshrelease_project', module_link: fr_item_link) )
				else
					transformed_objects << ( value[:fr_item_type].eql?('issue') ? I18n.t('change_activities.dissociated_freshrelease_task', module_link: fr_item_link) :
						I18n.t('change_activities.dissociated_freshrelease_project', module_link: fr_item_link) )
				end
			when :planned_end_date, :planned_start_date
				next if activity_object_changes.key?(:maintenance_window_name)
				date = activity_object_changes[key].last
				transformed_objects << I18n.t("ticket_activities.custom_field_name", field_name: renamed_label(key), content: account_format_date_in_user_time_zone(date))
			when :assets, :services
				populate_assets_activity transformed_objects, content, key
			when :added, :removed, :updated
				transformed_objects << I18n.t("change_activities.#{content[:type]}.#{key}")
			when :change_reason, :change_impact, :change_plan, :backout_plan, :change_review
				operation, label = content.first
				message = label.present? ? I18n.t("change_activities.planning.#{operation}", name: label) : I18n.t("change_activities.#{key}.#{content}")
				transformed_objects << message
			when :planning_section
					operation, label = content.first
					transformed_objects << I18n.t("change_activities.planning.#{operation}", name: label)
			when :custom_fields
				populate_custom_fields_activity transformed_data, activity_object_changes, key
			when :subject, :description
				populate_subject_activity transformed_data, activity, key
			when :requester_name
				populate_requester_activity transformed_objects, activity_object_changes, activity, content
			when :associate, :disassociate
				populate_devops_activity(transformed_objects, activity_object_changes, key)
			when :sla_policy
				transformed_objects << activity_changes(activity_object_changes, key, 'change_sla_policy', 'change_activities.sla_execution')
			when :due_by
				transformed_objects << due_by_activities(activity_object_changes, key)
			when :business_calendar
				transformed_objects << activity_changes(activity_object_changes, key, 'business_hour', 'change_activities.bh_execution')
			when :watchers
				populate_subscription_activity(transformed_objects, activity_object_changes, key)
      when :asset, :device, :resource, :business_service
        next unless Account.current.itam_powered_from_device42?
        populate_itam_association_activity(key, value, transformed_objects)
			when :change_risk_policy
				title, sub_content = populate_change_risk_policy(value)
				if title.present?
					transformed_data[:sub_contents] ||= []
					transformed_data[:sub_contents].concat(sub_content)
					transformed_objects << title
				end
			end
		end

		transformed_data[:content] = transformed_objects
		transformed_data
	end
	def renamed_label(key)
		Itil::ChangeField.change_fields_custom_labels[key.to_s.gsub('_name', '').to_sym]
	end

  def default_field_label(key)
    Itil::ChangeField.change_fields_default_labels(key.to_s.gsub('_name', '').to_sym)
  end

  def translate_approval_status(key)
    Itil::Approval.translate_approval_name(Itil::Approval::APPROVAL_TOKEN_BY_KEY[key])
  end

	def activity_changes(activity_changes, key, type, translation)
    return unless activity_changes[key].key?(:id)
    link = generate_link({
    type: type.to_sym,
    id: activity_changes[key][:id],
    name: activity_changes[key][:name],
    workspace_id: activity_changes.dig(key, :workspace_id)
    })
    return I18n.t(translation, link: link)
  end

  def due_by_activities(activity_changes, key)
    due_by = bold_tag(account_format_date_in_user_time_zone(activity_changes[key].last, {include_year: true}))
   	I18n.t('change_activities.set_due_time', due_by: due_by)
  end

	def parse_send_email_activity(obj, transformed_objects, email_type)
		if obj[:users].present?
			members = obj[:users].map { |member| generate_link({ type: :user, id: member[:id], name: member[:name] }) }.join(', ')
			transformed_objects.push(I18n.t("common_activities.system_changes.send_#{email_type}", members: members))
		end
		if obj[:cabs].present?
			cabs = obj[:cabs].map { |cab| generate_link({ type: :cab, id: cab[:id], name: cab[:name] }) }.join(', ')
			transformed_objects.push(I18n.t("change_activities.system_changes.send_#{email_type}_cab", members: cabs))
		end
		parse_send_email_activity_for_groups(obj, transformed_objects, email_type)
		return if obj[:external_emails].blank?
		bold_emails = obj[:external_emails].map { |email| bold_tag(email) }
		transformed_objects.push(I18n.t("common_activities.system_changes.send_#{email_type}", members: bold_emails.to_sentence))
	end

	def parse_send_email_activity_for_groups(obj, transformed_objects, email_type)
		if obj[:requester_groups].present?
			req_groups = obj[:requester_groups].map { |req_groups| generate_link({ type: :requester_groups, id: req_groups[:id], name: req_groups[:name], workspace_id: req_groups[:workspace_id]}) }.join(', ')
			transformed_objects.push(I18n.t("common_activities.system_changes.send_#{email_type}_rq_group", groups: req_groups))
		end
    if obj[:agent_groups].present?
      agent_groups = obj[:agent_groups].map { |group| generate_link({ type: :group, id: group[:id], name: group[:name], workspace_id: group[:workspace_id] }) }.join(', ')
      transformed_objects.push(I18n.t("common_activities.system_changes.send_#{email_type}_ag_group" , groups: agent_groups))
    end
	end

	def transform_send_approval_mail_to_group(send_approval_mail_changes)
		return if send_approval_mail_changes.empty?
		group_names = send_approval_mail_changes.map { |approval_group| approval_group[:approval_group_name] }.to_sentence
		I18n.t("change_activities.system_changes.send_approval_mail_to_group",  approval_groups: group_names)
	end

	def transform_workflow_approval_failed_activity(workflow_approval_failed_changes)
		group_names = workflow_approval_failed_changes.map { |approval_group| approval_group[:approval_group_name] }.to_sentence
		I18n.t('change_activities.system_changes.approval_group_failure', approval_groups: group_names)
	end

	private

	def populate_change_risk_policy(value)
		return [nil, nil] unless Account.current.itsm_change_risk_mgmt?

		svc = ActivitiesLog::Services::ChangeRiskPolicyActivityService.new(value, self)
		risk_activity_lines = svc.build_risk_delta_lines
		[svc.change_risk_field_updated_content_line, risk_activity_lines]
	end
end
