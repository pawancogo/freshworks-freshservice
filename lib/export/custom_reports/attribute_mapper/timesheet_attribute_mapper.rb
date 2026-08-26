# frozen_string_literal: true

class Export::CustomReports::AttributeMapper::TimesheetAttributeMapper < Export::CustomReports::AttributeMapper::AnalyticsAttributeMapper
  private

  TS_RESOURCE_MAPPING = {
    ticket_id: { label: 'ID', resource: 'helpdesk_ticket', association_label: 'Ticket' },
    user_name: { label: 'Name', resource: 'helpdesk_user', association_label: 'Agent' }
  }

  def module_name
    'helpdesk_timesheet'
  end

  def attribute_association(name)
    TS_RESOURCE_MAPPING[name]
  end

  def same_association(association_resource)
    association_resource == module_name
  end

  def association_with_same_resource?(association_label)
    Export::CustomReports::Constants::Ticket::SAME_RESOURCE_ASSOCIATION_ATTRIBUTE.include? association_label
  end

  def fetch_custom_attribute(_name)
    nil # custom attribute fetch is not required
  end
end
