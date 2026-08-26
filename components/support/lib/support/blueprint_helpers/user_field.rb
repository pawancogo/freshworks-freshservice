# frozen_string_literal: true

module Support::BlueprintHelpers::UserField
  def value(field, current_user)
    case field.field_type
    when :default_email then
      email_field_value(current_user)
    when :default_department then
      current_user.department_names.join(',')
    when :default_reporting_manager then
      current_user.reporting_manager.try(:name)
    else
      current_user.safe_send(field.name)
    end
  end

  def choices(field)
    return location_choices if field.field_type.eql?(:default_location_id)
    field.choices
  end

  def email_field_value(current_user)
    Account.current.freshid_org_v2_enabled? ? current_user.email
    : current_user.user_emails.collect(&:email).join(',')
  end

  def location_choices
    Cmdb::Location.get_locations(Account.current).each_with_object([]) do |field, arr|
      arr << { name: field[1], value: field[0], level: field[2]}
    end
  end
end
