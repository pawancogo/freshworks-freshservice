# frozen_string_literal: true

require "#{Rails.root}/spec/support/business_calendars_helper.rb"
module BusinessCalendarSandboxHelper
  include BusinessCalendarsHelper
 ACTIONS = [:deleted, :modified, :added]

  def businesscalendar_data
    bc_data = {business_calendar: {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_businesscalendar_data")
      if data.empty?
        bc_data[:business_calendar].delete(action)
      else
        bc_data[:business_calendar][action] = data
      end
    end
    bc_data
  end

  def added_businesscalendar_data
    added_bc_data = {}
    3.times do
      bc = create_business_calendar({account_id: Account.current.id})
      bc.time_zone = "Chennai"
      added_bc_data.merge!({"#{bc.id}.txt": Hash[bc.attributes.except("account_id", "created_at", "updated_at")]}) if bc.save
    end
    added_bc_data
  end

  def modified_businesscalendar_data
    bc = Account.current.business_calendar.last
    return {} unless bc
    old_value = bc.name
    bc.name = Faker::Name.name
    bc.save ? {"#{bc.id}.txt": {name: [old_value , bc.name]}} : {}
  end

  def deleted_businesscalendar_data
    bc = Account.current.business_calendar.where(is_default: false).last
    return {} unless bc
    deleted_data = {"#{bc.id}.txt": Hash[bc.attributes.except("account_id", "created_at", "updated_at")]}
    bc.destroy ? deleted_data : {}
  end
end
