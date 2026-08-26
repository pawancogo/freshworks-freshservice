# frozen_string_literal: true

module Sandbox::ReverseSync::CopyableDataHelper
  include Sandbox::WfCopyableListsHelper

  def prepare_copyable_data(records)
    return {} if records.blank?
    @copyable_lists = {
      req_group_list: [],
      users_list: [],
      tags_list: []
    }

    helper_method_router(records)
    helper_method_router(Account.current.users.where(id: @copyable_lists[:users_list]))

    result = {
      copyable_user_list: Account.current.users.where(id: @copyable_lists[:users_list]).to_a,
      copyable_requestergroup_list: Account.current.requester_groups.where(id: @copyable_lists[:req_group_list]).to_a
    }
    load_ar_data(result[:copyable_user_list], TABLE_ASSOCIATIONS.dig('User', :preloader))
    load_ar_data(result[:copyable_requestergroup_list], TABLE_ASSOCIATIONS.dig('Itil::RequesterGroup', :preloader))
    result
  end

  def helper_method_router(records)
    case records.first.class.name
    when 'Helpdesk::TicketField'
      add_req_group_lookup_data('ticket')
    when 'Itil::ChangeField'
      add_req_group_lookup_data('change')
    when 'Helpdesk::SlaPolicy', 'Helpdesk::OlaPolicy'
      fetch_sla_and_ola_policies_users(records)
    when 'BusinessCalendar'
      fetch_business_cal_users(records)
    when 'BusinessRule'
      br_copyable_user(records)
      br_copyable_rg(records)
    when 'Itil::Cab'
      cab_copyable_users(records)
    when 'Itil::Department'
      department_copyable_users(records)
    when 'User'
      contact_field_copyable_users(records)
    when 'Workflow::WfBase'
      workflow_copyable_users(records)
    end
  end

  def fetch_sla_and_ola_policies_users(policies)
    policies.each do |policy|
      condition_array = policy.conditions['any'] || policy.conditions['all']
      condition_array.each do |con|
        copyable_data(:users_list, con['value']) if USER_LOOKUP_SOURCES.include?(con['data_source'])
      end
    end
  end

  def fetch_business_cal_users(calendars)
    calendars.each do |bcal|
      next if bcal.condition_data.blank?
      condition_array = bcal.condition_data['any'] || bcal.condition_data['all']
      condition_array.each do |con|
        copyable_data(:users_list, con['value']) if USER_LOOKUP_SOURCES.include?(con['data_source'])
      end
    end
  end

  def cab_copyable_users(cabs)
    users_list = Account.current.agent_groups.where(group_id: cabs.collect(&:id)).pluck(:user_id)
    copyable_data(:users_list, users_list)
  end

  def department_copyable_users(departments)
    users_list = Account.current.departments.where(id: departments.collect(&:id)).where.not(head_id: nil).pluck(:head_id)
    copyable_data(:users_list, users_list)
  end

  def contact_field_copyable_users(users)
    users_list = ContactFieldData.where(user_id: users.collect(&:id), account_id: Account.current.id).where.not(long_uc01: nil).pluck(:long_uc01)
    copyable_data(:users_list, users_list)
  end

  def workflow_copyable_users(workflows)
    workflows.each do |workflow|
      @workflow_context = workflow
      condition_node
      action_node
      reader_node
      event_node
    end
  end
end
