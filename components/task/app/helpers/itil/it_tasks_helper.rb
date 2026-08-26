module Itil::ItTasksHelper
	include Itil::ItilHelperMethods
	include FormService::UiHelperMethods

	OLA_DUE_DETAIL_MAP = {
		ticket: {
			translation_key: 'itil.it_tasks.task_due',
			due_value_key: 'due_by'
		}, problem: {
			translation_key: 'itil.it_tasks.task_due',
			due_value_key: 'due_by'
		}, change: {
			translation_key: 'itil.it_tasks.task_due_cr',
			due_value_key: 'planned_end_date'
		}, release: {
			translation_key: 'itil.it_tasks.task_due_cr',
			due_value_key: "planned_end_date"
		}
	}.freeze

	def my_tasks_tabs
		fields = [
				['upcoming_tasks', t('itil.task.types.upcoming'), itil_my_tasks_path(:task_type => :open)],
				['inprogress_tasks', t('itil.task.types.inprogress'), itil_my_tasks_path(:task_type => :inprogress)],
				['completed_tasks', t('itil.task.types.completed'), itil_my_tasks_path(:task_type => :completed)]
		]
		ul fields.map { |t|
			next if !t[4].nil? && !t[4]
			link_to t[1], "##{t[0]}", "data-remote-load" => t[2], :id => "#{t[0]}Tab"
		}, {
					 :class => "tabs",
					 "data-tabs" => "tabs"
			 }
	end



	def task_editable?(task,user_groups,can_manage_tkt_tasks)
         can_edit = (task.owner_id && task.owner_id == current_user.id ) || (task.group_id && task.group_id.in?(user_groups)) 
         task.taskable_type.eql?("Project") ? true : task.taskable.is_a?(Helpdesk::Ticket) ? (can_edit || can_manage_tkt_tasks ) && !task.taskable.status.eql?(::Ticket::TicketField::TicketStatus::CLOSED) : (can_edit || verify_itil_tasks_permission?(task.taskable) )
	end

	def geticon itil_type
		case itil_type
			when "problem"
				["icon-bug", "PRB"]
			when "change"
				["icon-shield", "CHN"]
			when "release"
				["icon-bolt", "REL"]
			else
				["icon-ticket", "INC"]
		end
	end

	def agent_list
		[{type: 'owner_id', name: t("unassigned"), value: ''}] + current_account.all_agents_from_cache.map do |agent| { type: 'owner_id', name: agent.user.deactivated_name, value: agent.user_id } end
	end

	def group_list
		group_list = current_account.groups.exclude_archived_ws.where(workspace_id: current_user.workspaces&.map(&:display_id))
		[{type: 'group_id', name: t("unassigned"), value: ''}] + group_list.map { |group| { type: 'group_id', name: group.name, value: group.id } }
	end

	def agent_groups_list
		current_account.agent_groups.select('group_id, user_id').group_by(&:group_id).each_with_object({}) {|(k,v), hsh| hsh[k]  = v.map(&:user_id)}
	end

	def agent_group_info
		current_user.agent.groups.map do |group| { type: 'group_id', name: group.name, value: group.id } end 
	end

	def get_task_type_and_id task
		return "project", task["taskable_display_id"] if task["taskable_display_id"]
		mod_id = (task.keys & ['ticket_id', 'problem_id', 'change_id', 'release_id']).first
		type = mod_id[0..-4] # retirve only the module name
		return type, task[mod_id]
	end

	# 'notify before' - helpers
	def parse_notify_before notify_before
		time_factors = {:weeks => 1.week.to_i, :days => 1.day.to_i, :hours => 1.hour.to_i, :minutes => 1.minute.to_i}
		result = {:before_start => notify_before < 0}
		time_factors.each do |k, v|
			next if (notify_before % v) != 0
			result[:notify_before] = (notify_before.abs/v)
			result[:time_unit] = k
			return result
		end
	end

	# To be optimzed : Duplicated from application_helper as it is not accessible from tasks_controller
	def format_task_date(date_time, options={})
	    return "--" if date_time.nil?
	    time_format = current_account.date_type(options[:format])
	    I18n.l date_time , :format => time_format
  	end

  	def task_field_values(field, item)
	    (field[:name] == 'due_date' && item.due_date.nil?) ? Time.end_of_workday(Time.roll_forward(1.day.from_now)) : item.send(field[:name])
  	end

  	def task_form_fields
      Itil::ItTaskFormFieldBlueprint.render_as_hash(Account.current.send("#{FormService::Constants::FORM_MODULES.key(@parent_mod)}_form").active_fields, view: :private_api)
  	end

	def get_dropdown_choices(field, task_object = Itil::ItTask.new, parent_object)
	  case field[:name].to_sym
	  when :group_id
		get_group_choices(task_object, parent_object)
	  when :owner_id
	    current_account.agents_from_cache.each_with_object({}) { |agent, agent_hash| agent_hash[agent.name] = agent.user_id }
	  when :status
	  	statuses = field[:choices].each_with_object({}) { |choice, hsh| hsh[choice.id] = choice.translated_value(true) }
        if task_object.status
	        status = task_object.status_details
	        statuses[status.id] = "#{status.translated_value(true)} (#{I18n.t('agent.status.deleted')})" if status&.soft_deleted?
        end
        statuses.invert
	  when :notify_before
	  	Itil::ItTask.notify_time_options.each_with_object({}) { |arr, hsh| hsh[arr[0]] = arr[1] }
	  else
	    field[:choices].each_with_object({}) do |choice, hash|
	    	hash[choice.translated_value] = choice.id
	    end
	  end
	end

  	def dropdown_field?(type)
      Itil::ItTaskFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type] == :custom_dropdown
  	end

	def custom_fields(tasks)
		task_custom_fields = tasks.map { |task| [task.id, task.custom_field_hash_v2(true)] }.to_h
		lookup_fields(task_custom_fields)
		task_custom_fields
	end

	# This method will update the custom_fields_hash_v2 with the resolved lookup values to custom_fields_with_values
	# to reduce the further lookup calls for each item
	def lookup_fields(task_custom_fields)
		lookup_fields = merge_lookup_fields(task_custom_fields)
		return if lookup_fields.blank?

		resolved_data = compute_lookup_field_values(lookup_fields)
		update_lookup_items(resolved_data, task_custom_fields)
	end

	# Merges lookup fields from the given items into a single hash
	def merge_lookup_fields(task_custom_fields)
		lookup = {}
		task_custom_fields.values.each do |task_fields|
			task_fields.each do |field|
				next unless all_lookup?(field) && field[:value].is_a?(Hash)

				data = field[:value][:value]
				next if data.blank?

				data = [data.to_i] unless data.is_a?(Array)
				lookup[field[:value][:id]] = (lookup[field[:value][:id]] || []).concat(data)
			end
		end
		lookup
	end

	# Computes the values for the lookup fields
	def compute_lookup_field_values(lookup_fields)
        resolved_data = {}
        lookup_fields.each do |lookup_id, data|
			values_list = resolve_lookup_value(lookup_id, data)
			values_list.each do |value|
                key = resolved_key_for(lookup_id, value[0])
                resolved_data[key] = { id: value[0], value: value[1] }
                resolved_data[key][:email] = value[2] if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(lookup_id.to_i) && value.length > 2
			end
		end
		resolved_data
	end

    def resolve_lookup_value(lookup_id, data)
        return bo_source_values(lookup_id.split('_').last, data) if lookup_id.to_s.starts_with?('bo_')

        return LookupFields::ViewHandler.get_datasource_value(lookup_id.to_i, data) unless LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(lookup_id.to_i)

        Account.current.all_users.where(id: data, deleted: false).select('id', 'name', 'email').map { |u| [u[:id], u[:name], u[:email]] }
	end

	# Updates the items with the resolved lookup field values
	def update_lookup_items(resolved_data, task_custom_fields)
		task_custom_fields.each do |task_id, task_fields|
			task_fields.each do |field|
				next unless all_lookup?(field) && field[:value].is_a?(Hash)

				lookup_id = field[:value][:id]
				data = field[:value][:value]
				next if data.blank?

				field.delete(:value)
				if data.is_a?(Array)
					field[:value] = data.map { |d| resolved_data[resolved_key_for(lookup_id, d.to_i)] }
				else
					field[:value] = resolved_data[resolved_key_for(lookup_id, data.to_i)]
				end
			end
			task_custom_fields[task_id] = task_fields
		end
	end

	# Generates the key used in resolved_data for a given lookup identifier and value id
	# we need to add the bo_ prefix to the lookup id becasue the item ID of the custom Objects can be same for multiple custom Objects
	def resolved_key_for(lookup_id, value_id)
		if lookup_id.to_s.starts_with?('bo_')
			"#{lookup_id.to_s}_#{value_id}"
		else
			value_id
		end
	end

	def fetch_attachments(task)
		task_custom_fields_hash = task.custom_field_hash_v2
		attachment_ids = task.collect_attachment_ids(task_custom_fields_hash.map(&:stringify_keys))
		attachments = Account.current.itil_attachments.where(id: attachment_ids)
    Helpdesk::AttachmentBlueprint.render_as_json(attachments, view: :private_api)
	end

	private

	def attachment?(type)
	  type == 'attachment'
	end

	def all_lookup?(field)
		field[:type] == 'lookup_bigint' || field[:type] == 'multi_lookup'
	end

	def get_sub_module(field)
	  return CUSTOM_FIELD if custom_field?(field)
	end

	def get_group_choices(task_object, parent_object)
		if parent_object.nil?
			ws = task_object.workspace
		else
			ws = task_object.id.nil? ? parent_object.workspace : task_object.workspace
		end
		ws.groups_from_cache.each_with_object({}) { |group, group_hash| group_hash[group.name] = group.id }
	end
end
