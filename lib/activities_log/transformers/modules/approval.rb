# frozen_string_literal: true

module ActivitiesLog::Transformers::Modules::Approval
	def approval_chain(operation, activity)
		return {} unless show_parallel_approval_activities?(activity[:content][:changes][:misc_changes])

		activity_changes = activity[:content][:changes][:model_changes]
		return {} unless operation.to_sym == :update && activity_changes&.key?(:config_type)

		config_type_name = I18n.t("approval_activities.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[activity_changes[:config_type][1]]}")
		content = I18n.t('approval_activities.chain_rule_updated', config_type: config_type_name)
		{ content: content }
	end

	def approval_set(operation, activity)
		return {} unless show_parallel_approval_activities?(activity[:content][:changes][:misc_changes])

		activity_changes = activity[:content][:changes][:model_changes]
		return {} if activity_changes.blank?

		if operation.to_sym == :create
			config_type_name = I18n.t("approval_activities.approval_group.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[activity_changes[:config_type][1]]}")
			approval_group_data = { content: I18n.t('approval_activities.approval_group.created', name: activity_changes[:name][1], config_type: config_type_name) }
		else
			return {} if group_status_changed_by_child_approval?(activity_changes, activity[:content][:changes][:misc_changes])

			approval_group_data = construct_approval_group_update_data(operation, activity_changes, activity[:content][:properties][:name])
		end

		if activity_changes[:approvers_added].present?
			approver_links = []
			activity_changes[:approvers_added].each do |member_hsh|
				approver_links << get_approval_member_link(nil, member_id: member_hsh[:id], member_name: member_hsh[:name])
			end
			approval_group_data[:sub_contents] ||= []
			approval_group_data[:sub_contents] << I18n.t('approval_activities.approval_group.approvers_added', link: approver_links.join(', '))
		end

		return {} if approval_group_data[:sub_contents].blank?

		approval_group_data
	end

	def construct_approval_group_update_data(operation, activity_changes, approval_group_name)
		approval_group_data = {}
		approval_group_data[:sub_contents] ||= []

		activity_changes.each do |key, value|
			case key.to_sym
				when :name
					approval_group_data[:sub_contents] << I18n.t('approval_activities.approval_group.name', old_name: value[0], new_name: value[1])
				when :config_type
					config_type_name = I18n.t("approval_activities.approval_group.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[value[1]]}")
					approval_group_data[:sub_contents] << I18n.t('approval_activities.approval_group.config_type', config_type: config_type_name)
				when :status
					next unless Itil::Approval::APPROVAL_TOKEN_BY_KEY[value[1]].eql?(:cancelled)

					approval_group_data[:content] = I18n.t('approval_activities.approval_group.cancelled', name: approval_group_name)
					approver_links = []
					activity_changes[:approvers_cancelled].each do |member_hsh|
						approver_links << get_approval_member_link(nil, member_id: member_hsh[:id], member_name: member_hsh[:name])
					end
					approval_group_data[:sub_contents] ||= []
					approval_group_data[:sub_contents] << I18n.t('approval_activities.approval_group.approvers_cancelled', link: approver_links.join(', '))
			end
		end
		approval_group_data[:content] ||= I18n.t('approval_activities.approval_group.updated', name: approval_group_name)
		approval_group_data
	end

	def group_status_changed_by_child_approval?(activity_changes, misc_changes)
		!activity_changes.key?(:config_type) && activity_changes.key?(:status) && (!(Itil::Approval::APPROVAL_TOKEN_BY_KEY[activity_changes[:status][1]].eql?(:cancelled)) ||
			misc_changes.present? && misc_changes[:child_initiated_status_change])
	end

	def get_approval_member_link(activity_changes, member_id: nil, member_name: nil)
		generate_link({
			type: :user,
			id: member_id || activity_changes[:member_id].last,
			name: member_name || activity_changes[:member_name].last
		})
	end

	def show_parallel_approval_activities?(misc_changes)
		Account.current.parallel_approvals? && misc_changes.present? && !misc_changes[:approvals_version].to_i.zero?
	end

	def get_proceed_when
		return unless @changes.key?(:proceed_when)
		label = get_action_labels(:proceed_when)
		proceed_when_changes = @changes.delete(:proceed_when)
		get_humanized_changes(:target, label, proceed_when_type(proceed_when_changes[0]), proceed_when_type(proceed_when_changes[1]))
	end

	def proceed_when_type(val)
		return nil if val.nil?
		type = Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_KEY[val].to_s
		if val == Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:approval_status]
			type = "ticket_" + type if @module_type.eql?(:ticket)
			type = "change_" + type if @module_type.eql?(:change)
		end
		I18n.t("js_translations.workflows.proceed_when_types.#{type}")
	end

	def request_for_approval_changes(changes, mod_type)
		msg = []
		if changes.key?(:mail_list)
			old_mail_list, new_mail_list = transform_mail_list(changes, mod_type)
			if old_mail_list.present? && new_mail_list.blank?
				@humanized_changes[:sub_contents] << action_trans("node.destroy.default_action", { label: get_action_labels(:send_approval_mail), value: old_mail_list } )
				# if send_approval_mail action is removed, then don't capture approval_type and approval_group_name changes. Capture mail_list changes alone
				return
			end
			msg << get_message(:send_approval_mail, old_mail_list, new_mail_list)
		end
		msg << approval_type_changes(changes) if changes.key?(:approval_type)
		msg << approval_group_name_changes(changes) if changes.key?(:approval_group_name)
		msg << approval_group_template_changes(changes) if changes.key?(:approval_group_template)
		@humanized_changes[:sub_contents] << msg.join('. ')
	end

	def transform_mail_list(changes, mod_type)
		old_mail_list, new_mail_list = changes[:mail_list]
		if mod_type == :change
			old_mail_list = get_mail_list(changes.dig(:mail_list, 0))
			new_mail_list = get_mail_list(changes.dig(:mail_list, 1))
		end
		[parse_value(old_mail_list), parse_value(new_mail_list)]
	end

	def approval_type_changes(changes)
    old_approval_type = approval_group_approval_type(changes.dig(:approval_type, 0))
		new_approval_type = approval_group_approval_type(changes.dig(:approval_type, 1))
		get_message(:approved_by, old_approval_type, new_approval_type)
	end

	def approval_group_name_changes(changes)
		old_group_name = changes.dig(:approval_group_name, 0)
		new_group_name = changes.dig(:approval_group_name, 1)
		get_message(:approval_group_name, old_group_name, new_group_name)
	end

	def approval_group_template_changes(changes)
		old_template = changes.dig(:approval_group_template, 0)
		new_template = changes.dig(:approval_group_template, 1)

		if old_template.blank?
			action_trans('node.create.target', {
				label: get_action_labels(:approval_group_template),
				value: template_type_label(new_template)
			})
		else
			action_trans('node.update.default_action', {
				label: get_action_labels(:approval_group_template),
				old_val: template_type_label(old_template),
				new_val: template_type_label(new_template)
			})
		end
	end

	def template_type_label(value)
		type_key = value.to_i.zero? ? 'default' : 'custom'
		I18n.t("audit_log.change_config.field_types.#{type_key}")
	end

	def parse_value(value)
		value.is_a?(Array) ? value.join(', ') : value
	end

	def get_message(config, old_val, new_val)
		if old_val.blank?
			msg = action_trans("node.create.default_action", { label: get_action_labels(config), value: new_val })
		elsif new_val.present?
			msg = action_trans("node.update.default_action", { label: get_action_labels(config), old_val: old_val, new_val: new_val })
		else
			msg = action_trans("node.destroy.default_action", { label: get_action_labels(config), value: old_val })
		end
		msg
	end

	def approval_group_approval_type(key)
		return nil if key.nil?
		Itil::Approval.translate_approval_type_name(key.to_i)
	end
end
