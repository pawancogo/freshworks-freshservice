# frozen_string_literal: true

module Enrichment::ActivityServices::Helper

	include Enrichment::Constant
	MS_MODULE_COL = {ticket: :prefered_ff_col , change: :column_name }

	def parse_system_changes(actions_captured, act_on, actions_performed, rule_type = nil)
		filtered_system_changes = actions_captured ? actions_captured : {}
		filtered_system_changes.delete_if { |key,value| value.blank? }
		is_tkt = act_on.is_a?(Helpdesk::Ticket)
		is_change = act_on.is_a?(Itil::Change)
		is_ci = act_on.is_a?(Cmdb::ConfigItem)
		account = act_on.account
		custom_fields = {}
		ms_field_pattern = is_tkt ? Import::CustomField::MSF_VIR_COL_PREFIX[:ticket] : Itil::ChangeField::MSCF_COL_PREFIX
		# Use a regex to match 'loop_executed_' followed by digits
		loop_executed_pattern = /^loop_executed_\d+$/
		# Append choices and remove choices for MS fields will come here
		delta_updates = {}
		account_id_pattern = "_#{account.id}"
		return handle_asset_field_changes(filtered_system_changes, act_on, account, actions_performed) if is_ci #and act_on.changes != {}
		# TO DO: prevent pushing already assigned values (act_on.changes == {}) to central to avoid redundant acitvities
		actions_performed.each_with_index do |action, indx|
			case action[:name].to_sym
				when :priority
					filtered_system_changes[:priority] = {
						id: action[:value],
						name: act_on.priority_name
					}
				when :status
					filtered_system_changes[:status] = {
						id: action[:value],
						name: act_on.status_name 
					}
				when :group_id
					id = action[:value].to_i
					group_name = act_on.group.nil? ? NONE : act_on.group_name
					filtered_system_changes[:group] = {
						id: id,
						name: group_name
					}
					filtered_system_changes[:group].merge!({ workspace_id: act_on.group.workspace_id }) if act_on.group.present?
				when :impact
					filtered_system_changes[:impact] = {
						id: action[:value],
						name: act_on.impact_name
					}
				when :approval_status
					filtered_system_changes[:approval_status] = {
						id: action[:value],
						name: Itil::Approval::APPROVAL_STATUS_NAME_BY_KEY[act_on.approval_status]
					}
				when :source	
					filtered_system_changes[:source] = {
						id: action[:value],	
						name: act_on.source_name
					}
				when :urgency
					filtered_system_changes[:urgency] = {
							id: action[:value],
							name: act_on.urgency_name
					}
				when :due_by, :update_ticket_due_by
					filtered_system_changes[:due_by] = {
						date_time: act_on.due_by,
					}
				when :risk
					filtered_system_changes[:risk] = {
						id: action[:value],
						name: act_on.risk_type
					}
				when :change_type
					filtered_system_changes[:change_type] = {
						id: action[:value],
						name: act_on.change_type_name
					}
				when :ticket_type
					filtered_system_changes[:ticket_type] = action[:value]
				when :department_id
					id = action[:value].to_i
					department_name = act_on.department.nil? ? NONE : act_on.department_name
					filtered_system_changes[:department] = {
						id: id,
						name: department_name
					}
        when :subflow_executed
          filtered_system_changes[action[:subflow_node]] = { action[:subflow_execution_id] => indx }
        when loop_executed_pattern
        	filtered_system_changes["#{action[:loop_node]}_#{action[:counter]}"] = { action[:loop_execution_id] => indx }
        when :subflow_data_mismatch
          filtered_system_changes[:subflow_data_mismatch] = { args: action[:value] }
        when :loop_invalid_collection
          filtered_system_changes[:loop_invalid_collection] = { args: action[:value] }
				when :set_nested_fields
					unless action[:category_name] =~ /#{account_id_pattern}/
						field_value = action[:value].blank? ? NONE : action[:value]
						filtered_system_changes[:category_name] = field_value
						if action[:nested_rules] && !action[:nested_rules].empty?
							action[:nested_rules].each do |nested_rule|
								field_value = nested_rule[:value].blank? ? NONE : nested_rule[:value]
								filtered_system_changes[:"#{nested_rule[:name]}_name"] = field_value
							end
						end
					else
						filtered_system_changes[:custom_fields] ||= []
						field_value = action[:value].blank? ? NONE : action[:value]
						custom_fields[action[:category_name]] = field_value
						if action[:nested_rules] && !action[:nested_rules].empty?
							action[:nested_rules].each do |nested_rule|
								field_value = nested_rule[:value].blank? ? NONE : nested_rule[:value]
								custom_fields[nested_rule[:name]] = field_value
							end
						end
					end
				when :mark_as_spam
					filtered_system_changes[:spam] = 1
				when :delete_ticket
					filtered_system_changes[:deleted] = 1
				when /#{ms_field_pattern}/
					if (is_change || is_tkt) && action[:setter].in?(MS_FIELD_SETTER)
						action_name = action[:name].split("___")
						if action_name.length == 2
							operation_type = action_name.first
							name = action_name.last
							filtered_system_changes[:delta_updates] ||= []
              action_hsh = action.merge!({ name: name })
              value_list = safe_send("#{action[:field_type]}_values", action_hsh, account, act_on)
							delta_updates[name] ||= []
							delta_updates[name].push({operation_type: operation_type, value_list: value_list.uniq})
						else
							filtered_system_changes[:custom_fields] ||= []
							name = action_name.last
							custom_fields[name] ||= []
              action_hsh = action.merge!({ name: name })
              value_list = safe_send("#{action[:field_type]}_values", action_hsh, account, act_on)
							custom_fields[name].concat(value_list)
							custom_fields[name].uniq!
						end
					end
        when /#{Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']}/
          filtered_system_changes[:custom_fields] ||= []
          value_list = custom_lookup_values(action, account, act_on)
          custom_fields[action[:name]] = value_list if value_list.present?
				when /#{account_id_pattern}/
					filtered_system_changes[:custom_fields] ||= []
					custom_fields[action[:name]] = action[:value]
				when :responder_id, :owner_id
					responder_name = act_on.responder.nil? ? NONE : act_on.responder_name
					filtered_system_changes[:assigned_to_agent] = {
						id: act_on.responder.try(:id) || 0,
						name: responder_name
					}
					if act_on.responder.nil? && action[:value].present? && act_on.group_id.present?
						failure_msg_arr = ['activities_log.assigned_to_agent_failure_message']
						failure_msg_arr << { locale: :en } if action[:name] == :responder_id
						filtered_system_changes[:assigned_to_agent].merge!(failure_message: I18n.t(*failure_msg_arr))
					end
				when :trigger_webhook
					filtered_system_changes[:trigger_webhook] = 1
				when :skip_notification
					filtered_system_changes[:skip_notification] = 1
				when :orchestration
					filtered_system_changes[:orchestration] = {
							app_name: action[:value][:app_name],
							app_action: action[:value][:app_action],
							status: action[:value][:status]
					}
				when :webrequest, :timer
					key = action[:name].to_sym
					filtered_system_changes[key] = {
					    node_name: action[:value][:node_name],
					    status: action[:value][:status]
					    }
					filtered_system_changes[key][:reason] = action[:value][:reason] if key == :timer
			  when :expression
					filtered_system_changes[:expression] ||= []
		    	filtered_system_changes[:expression].push({
					    node_name: action[:value][:node_name],
					    status: action[:value][:status]
					    })
				when :notify_before
					filtered_system_changes[:notify_before] = action[:value].to_i
				when :due_in
					filtered_system_changes[:due_date] = act_on.due_date
				when :planned_start_date
					filtered_system_changes[:planned_start_date] = act_on.planned_start_date
				when :planned_end_date
					filtered_system_changes[:planned_end_date] = act_on.planned_end_date
				when :planned_effort
					filtered_system_changes[:planned_effort] = act_on.planned_effort
				when :workspace_id
					filtered_system_changes[:workspace] = {
						id: action[:value].to_i,
						name: act_on.workspace_name
					}
				when :generate_document
					next unless action[:value].is_a?(Hash) && action.dig(:value, :message).present?
					filtered_system_changes[:generate_document] ||= {}
					filtered_system_changes[:generate_document][:messages] ||= []
					filtered_system_changes[:generate_document][:messages].push(action[:value][:message])
				else
					handle_alert_automator_changes(act_on, action, filtered_system_changes, is_tkt, rule_type)
			end
		end
		handle_custom_fields(is_tkt, custom_fields, filtered_system_changes, account, act_on.is_a?(Itil::Problem)) if filtered_system_changes.key?(:custom_fields)
		# delta updates are currently available for ticket multiselect fields only
		handle_delta_fields(delta_updates, filtered_system_changes, account, act_on) if filtered_system_changes.key?(:delta_updates)
		filtered_system_changes
	end

	def handle_alert_automator_changes(act_on, action, filtered_system_changes, is_tkt, rule_type)
		return unless alert_automator_changes?(is_tkt, act_on, rule_type)

		case action[:name].to_sym
			when :category, :sub_category, :item_category
				filtered_system_changes[:"#{action[:name]}_name"] = action[:value]
			when :add_note
				filtered_system_changes[:add_note] ||= []
				filtered_system_changes[:add_note] << { private: action[:private] ? 1 : 0, to_emails: [] }
			when :add_tag
				filtered_system_changes[:add_tag] ||= []
				filtered_system_changes[:add_tag] << action[:value]
			when :subject
				filtered_system_changes[:subject] = {}
			when :department
				filtered_system_changes[:department] = {
					id: action[:value],
					name: act_on.department_name
				}
			else
		end
	end

	def alert_automator_changes?(is_tkt, act_on, rule_type)
		Ams::AlertWorkflowUtil.alert_automator_only_account? && rule_type == Va::Config::ALERT_WORKFLOW &&
			(is_tkt && act_on.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
	end

  def handle_asset_field_changes(system_changes, ci, account, actions)
    default_type_fields_to_transform = Cmdb::ConfigItem.default_type_fields_to_transform
    actions.each do |action|
      if action[:setter].present?
        handle_field_type(action, ci, account)
		system_changes[:type_fields] ||= []
		# Replace the ci_type_id with '_name' in the field_name
    if default_type_fields_to_transform.include?(action[:name].to_s)
      name_key = action[:name].to_s.split('_')[0..-2].join('_').concat('_name').to_sym
			if action[:value].empty?
				action[:value] = action[:value_text] = NONE
			else
     if Cmdb::ConfigItem::DEFAULT_CONSTANT_MAPPING.key?(name_key)
       action[:value_text] = Cmdb::ConfigItem::DEFAULT_CONSTANT_MAPPING.dig(name_key, value[0])
     elsif name_key.eql?(:asset_state_name)
					action[:value_text] = Cmdb::ConfigItem::ASSET_FIELD_TO_MODEL_MAP[name_key].constantize.find_by(state_id: action[:value].to_i, account_id: Account.current.id)&.name
				else
					action[:value_text] = Cmdb::ConfigItem::ASSET_FIELD_TO_MODEL_MAP[name_key].constantize.find_by(id: action[:value].to_i, account_id: Account.current.id)&.name
				end
			end
		end
		system_changes[:type_fields] << action
      elsif action[:name].eql?(:orchestration)
        system_changes[:orchestration] = {
            app_name: action[:value][:app_name],
            app_action: action[:value][:app_action],
            status: action[:value][:status]
        }
      elsif %i(webrequest timer).include?(action[:name])
        key = action[:name].to_sym
        system_changes[key] = {
            node_name: action[:value][:node_name],
            status: action[:value][:status]
            }
            system_changes[key][:reason] = action[:value][:reason] if key == :timer
      elsif action[:name].eql?(:expression)
        system_changes[:expression] ||= []
        system_changes[:expression].push({
            node_name: action[:value][:node_name],
            status: action[:value][:status]
            })
      else
        asset_fields_wrapper = Asset::FieldsWrapper.new
        if asset_fields_wrapper.hyperlink_activity_names.include?(action[:name])
          id = action[:value].to_i
          name = ci.send(action[:name]).nil? ? NONE : ci.send("#{action[:name].gsub('id', 'name')}")
          system_changes[action[:name]] = {
            id: id,
            name: name
          }
		else
			action[:value_text] = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[action[:value].to_i].capitalize if action[:name].eql?('impact')
			next if %w(send_email_to itil_email_to_requester send_email_to_group send_email_to_agent).include?(action[:name])
			system_changes[action[:name]] = action
        end
      end
	end
		system_changes
  end

  def handle_field_type(action, act_on, account)
    # uncomment the following line while introducing date_only field for asset_type_fields
    # action[:field_type] = 'date_only' and return if action[:date_only].eql?('true')
    action[:field_type] = 'date' if action[:date_field].eql?('true')
    action[:value] = custom_lookup_values(action, account, act_on).first if action[:setter] == 'update_to_lf'
  end

	def handle_delta_fields(delta_updates, filtered_system_changes, account, act_on)
		# delta updates are currently available for ticket multiselect fields only
		module_type = act_on.class.module_name
		column = Itil::MultiselectMethods::MS_MODULE_COL[module_type]
		fields = account.safe_send("memoized_all_#{module_type}_multi_select_fields").values.index_by(&column)
		delta_updates.each do |field_name, values|
			filtered_system_changes[:custom_fields] ||= []
			values.each do |value|
				filtered_system_changes[:custom_fields] << {
						name: fields[field_name].label,
						operation_type: value[:operation_type],
						value: value[:value_list].uniq
				}
			end
		end
	end

	def handle_custom_fields (is_tkt, custom_fields, filtered_system_changes,  account, is_problem)
		result = if is_tkt
			account.ticket_fields_from_cache
		else
			is_problem ? account.problem_fields_from_cache : account.change_fields_from_cache
		end
		custom_field_names = custom_fields.keys.map(&:downcase)
    non_flexi_fields = result.select { |field| custom_field_names.include?(field.prefered_ff_col) if field.all_multi_select_field? || field.lookup_field? }.group_by(&:prefered_ff_col)
		result = result.select{|field| custom_field_names.include?(field.name.downcase) }.group_by(&:name)
		result.merge!(non_flexi_fields) if non_flexi_fields.present?
		result.keys.each do |custom_field|
			field_value = custom_fields[custom_field].blank? ? NONE : custom_fields[custom_field]
			field_value = MODIFIED_FIELD if [:custom_paragraph,:custom_text].include?(result[custom_field].first.field_type.to_sym)
			filtered_system_changes[:custom_fields] << {
				name: result[custom_field].first.label,
				value: field_value,
				field_type: get_field_type(result[custom_field].first)
			}

			if result[custom_field].first.send(:nested_field?)
				nested_fields = is_tkt ? result[custom_field].first.nested_ticket_fields : result[custom_field].first.nested_fields
				nested_fields.each do |nested_field|
					field_name = custom_fields[nested_field.name].blank? ? NONE : custom_fields[nested_field.name]
					filtered_system_changes[:custom_fields] << {
						name: nested_field.label,
						value: field_name
					}
				end
			end
		end
	end

	def get_field_type(field)
		return '' if field.blank?
		return field.field_type unless field.field_type == 'custom_date' && field.is_a?(Helpdesk::TicketField)
		field.date_only? ? 'custom_date' : 'custom_date_time'
	end

  def custom_multi_select_dropdown_values(args, _account, act_on)
    picklist_model = act_on.is_a?(Helpdesk::Ticket) ? 'Helpdesk::PicklistValue' : 'Itil::PicklistValue'
    ActiveRecord::Base.const_get(picklist_model).values_by_display_ids(args[:value]).pluck(:value)
  end

  def get_lookup_field(field_name, account, module_name)
    col_name = (module_name == 'ci_type') ? 'name' : 'prefered_ff_col'
    account.safe_send("#{module_name}_fields_from_cache").detect { |f| (f.safe_send("#{col_name}") == field_name || f.name == field_name) && f.all_lookup_field? }
  end

  def custom_lookup_values(args, account, act_on)
    val = args.dig(:value).is_a?(String) ? args.dig(:value).split(',') : args.dig(:value)
		module_type = act_on.class.module_name
    module_name = (module_type == 'configitem') ? 'ci_type' : module_type
    lf = get_lookup_field(args[:name], account, module_name)
    return args.dig(:value) if lf.blank?
    lookup_value = (Account.current.custom_lookup_supported_for?(module_type) && lf.bo_lookup?) ? LookupFields::ViewHandler.bo_source_values(lf.bo_id, val) : LookupFields::ViewHandler.get_datasource_value(lf.data_source, val)
    return lookup_value.is_a?(Array) ? (lookup_value&.collect { |val| val[1] } || []) : Array(lookup_value)
  end
  alias_method :custom_multi_lookup_values, :custom_lookup_values
end
