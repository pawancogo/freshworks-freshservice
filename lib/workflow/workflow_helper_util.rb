# frozen_string_literal: true

module Workflow
  module WorkflowHelperUtil
    include Itil::ApprovalHelperMethods
    # these are extracted methods from va/action.rb.
    # :nocov:
    def handle_lookup_data(evaluate_on, values)
      Rails.logger.info("Handle Lookup Data : Values #{values.inspect}") if Account.current.logging_for_approval_workflow?
      user_list = fetch_user_lookup_data(evaluate_on)
      Rails.logger.info("Handle Lookup Data : after fetch user lookup data : user list :  #{user_list.inspect}") if Account.current.logging_for_approval_workflow?
      return user_list if user_list.blank?
      Rails.logger.info("Handle Lookup Data : User List is not empty :  #{user_list.inspect}") if Account.current.logging_for_approval_workflow?
      values.concat(user_list)
      Rails.logger.info("Handle Lookup Data : Values after concat :  #{values.inspect}") if Account.current.logging_for_approval_workflow?
      values
    end

    def fetch_user_lookup_data(evaluate_on)
      user_list = []
      lookup_data_value.each do |field|
        val = evaluate_on.field_value(field, :id)
        next if val.blank?
        user_list << val
      end
      user_list.flatten!
      user_list
    end

    def lookup_data_value
      return act_hash.dig(:email_to, 'lookup_data') if act_hash.dig(:email_to).present?
      return act_hash.dig(:lookup_data) if act_hash.dig(:lookup_data).present? && act_hash.dig(:lookup_data).is_a?(Array)
      return [act_hash.dig(:lookup_data)] if act_hash.dig(:lookup_data).present? && act_hash.dig(:lookup_data).is_a?(String)
      []
    end

    # rubocop:disable all
    def approval_mail_list
      if value.is_a?(Hash)
        if value["user_data"].present? || value["cab_data"].present? || value["reader_data"].present?
          values = []
          values = values.push(value["user_data"]).flatten.map(&:to_i) if value["user_data"].present?
          if value["reader_data"].present?
            array_reader_data_value = Array(value["reader_data"]) # if we configure single approval mail in action node, then we get value in string(single value). If more than one value we get as array.
            reader_data_value = array_reader_data_value.compact.flatten.map(&:to_i)
            values.concat(reader_data_value)
          end
          if value["cab_data"].present?
            cab_agents = Array(value["cab_agents"])
            cab_members = Account.current.agent_groups.where(group_id: value["cab_data"]).pluck(:user_id)
            cab_agents = cab_agents.map(&:to_i) & cab_members.flatten
            values.concat(cab_agents)
          end
        else
          values = value.values.flatten
          cab_members = Account.current.agent_groups.where(group_id: value.keys).pluck(:user_id)
          values = values.map(&:to_i) & cab_members
        end
      else
        # For change this is added for department head and reporting manager as value will be a string
        values = act_hash[:cab_data] ? (Array.wrap(value) - Array.wrap(act_hash[:cab_data])) : value
      end
      if act_hash[:cab_data].present? && act_hash[:cab_agents].present?
        cab_agents = Array(act_hash[:cab_agents])
        values = Array(values)
        cab_members = Account.current.agent_groups.where(group_id: act_hash[:cab_data]).pluck(:user_id)
        cab_agents = cab_agents.map(&:to_i) & cab_members.flatten
        values.delete(act_hash[:cab_agents])
        values.concat(cab_agents)
        values.uniq!
      end
      values
    end
    # rubocop:disable all

    def act_on_type(act_on)
      return :ticket if act_on.is_a?(Helpdesk::Ticket)
      :change if act_on.is_a?(Itil::Change)
    end

    def fetch_system_changes(act_on, va_action)
      return {} unless va_action.external_attr[:rule]
      if va_action.external_attr[:rule].is_a?(VaRule)
        system_changes = va_action.external_attr[:rule].collect_action_changes(act_on, {})
      else
        system_changes = va_action.external_attr[:rule].collect_action_changes(act_on, {}, va_action.external_attr[:rule].workflow, {}, act_on.workflow_owner)
      end
      system_changes
    end

    def get_dept_head(act_on, index_of_head, approvers, onb_or_offb_request = nil )
      department_head = onb_or_offb_request.present? ? onb_offb_dept_head(act_on, onb_or_offb_request) : act_on.department_head
      department_head ? approvers[index_of_head] = department_head.id : approvers.delete(Va::Action::DEPARTMENT_HEAD)
      approvers
    end

    def onb_offb_dept_head(act_on, onb_or_offb_request, department_head = nil)
      curr_account = Account.current || act_on.account
      onb_offb_form = act_on.onboarding? ? curr_account.employee_onboarding_form : curr_account.employee_offboarding_form
      dept_id = onb_or_offb_request.department_id
      # EOB GA CLEANUP - IF block
      if dept_id
        department_head = curr_account.departments.find_by(id: dept_id).try(:head)
        @auto_approver_id = (@auto_approver_id || []) << department_head.id if department_head && onb_offb_form.auto_approve?(:department)
      end
      department_head
    end

    def get_reporting_manager(act_on, index_of_reporting_manager, approvers, onb_or_offb_request = nil) # todo: clean up wf_send_email_cc_bcc_fields
      reporting_manager = onb_or_offb_request.present? ? onb_offb_reporting_manager(act_on, onb_or_offb_request) : act_on.actual_requester.reporting_manager
      reporting_manager ? approvers[index_of_reporting_manager] = reporting_manager.id : approvers.delete(Va::Action::REPORTING_MANAGER)
      approvers
    end

    def onb_offb_reporting_manager(act_on, onb_or_offb_request)
      curr_account = Account.current || act_on.account
      onb_offb_form = act_on.offboarding? ? curr_account.employee_offboarding_form : curr_account.employee_onboarding_form
      reporting_manager = onb_or_offb_request.reporting_manager
      reporting_manager_id = reporting_manager.try(:id)
      @auto_approver_id = (@auto_approver_id || []) << reporting_manager_id if reporting_manager_id && onb_offb_form.auto_approve?(:reporting_manager)
      reporting_manager
    end

    def get_impacted_services_owner(act_on, approvers)
      service_owners = act_on.config_service_items.includes(:agent).each_with_object(Set.new) { |item, result| result.add(item.agent.id) if item.agent }
      approvers.push(*service_owners)
    end

    def handle_lookup_fields(evaluate_on, users)
      user_list = user_lookup_data(evaluate_on, nil, users)
      return users if user_list.blank?
      users.concat(user_list)
    end

    def user_lookup_data(evaluate_on, field_list = nil, users = [])
      user_list = []
      lookup_fields = act_hash[:email_to].present? ? act_hash[:email_to]['sr_lookup_fields'] : act_hash[:sr_lookup_fields]
      lookup_fields.each do |item_id, fields|
        req_item = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: item_id)
        next if req_item.blank?
        value_hash = req_item.lookup_ids_hash
        fields.each do |field|
          user_list << value_hash[field['value']] if req_item.present? && value_hash[field['value']].present?
          users.delete(field['value'])
        end
      end
      user_list.flatten!
      user_list = Account.current.all_users.where(id: user_list).select(field_list) if field_list.present?
      user_list
    end

    def find_from_email(email_from, act_on)
      curr_account = Account.current || act_on.account
      "WorkspaceStrategies::Helpers::Workflow::#{curr_account.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('fetch_from_email', act_on, email_from)
    end

    def service_request_lookup?(act_on)
      act_on.is_a?(Helpdesk::Ticket) && act_on.service_request? && act_hash.key?(:sr_lookup_fields)
    end

    def lookup_data?(act_on)
      (act_on.is_a?(Helpdesk::Ticket) || act_on.is_a?(Itil::Change) || act_on.is_a?(Cmdb::ConfigItem)) && (act_hash.dig(:lookup_data).present? || (act_hash[:email_to].is_a?(Hash) && act_hash.dig(:email_to, 'lookup_data').present?))
    end
    # :nocov:
  end
end
