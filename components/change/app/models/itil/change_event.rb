# frozen_string_literal: true
class Itil::ChangeEvent < ApplicationRecord

  EVENT_TYPES = { :maintenance_window => 1, :blackout_window =>  2, :cab_meeting => 3}
  EVENT_TYPES_ID_TO_VAL = EVENT_TYPES.invert.freeze
  self.primary_key = :id
  self.table_name = "itil_change_events"

  belongs_to_account
  has_many :change_windows, class_name: 'Itil::ChangeWindow', foreign_key: :change_event_id, dependent: :destroy
  scope :maintenance_events, -> { where(event_type: EVENT_TYPES[:maintenance_window]) }
  scope :blackout_events, -> { where(event_type: EVENT_TYPES[:blackout_window]) }
  scope :cab_events, -> { where(event_type: EVENT_TYPES[:cab_meeting]) }

  def additional_info=(val)
    write_attribute(:additional_info, val.to_json) unless val.nil?
  end

  def criteria=(val)
    write_attribute(:criteria, val.blank? ? nil : val.to_json) 
  end

  def reminder_info=(val)
    write_attribute(:reminder_info, val.to_json) unless val.nil?
  end

  def additional_info
    value = read_attribute(:additional_info)
    value.is_a?(String) ? JSON.parse(value) : value
  end

  def repeat_info
    additional_info && additional_info["repeat_info"]
  end

  def event_type_hash
    {
      id: event_type,
      name: Itil::ChangeEvent::EVENT_TYPES_ID_TO_VAL[event_type]
    }
  end

  def criteria
    value = read_attribute(:criteria)
    value.is_a?(String) ? JSON.parse(value) : value
  end

  def reminder_info
    value = read_attribute(:reminder_info)
    value.is_a?(String) ? JSON.parse(value) : value
  end

end
