# frozen_string_literal: true
class Itil::CabAgenda < ApplicationRecord

  self.primary_key = :id
  self.table_name = "cab_agenda"

  xss_sanitize only:[:comments], html_sanitize: [:comments]

  belongs_to_account
  belongs_to :change_window ,:class_name => "Itil::ChangeWindow", inverse_of: :cab_agenda
  belongs_to :itil_change, class_name: "Itil::Change", foreign_key: :change_id

  AGENDA_REMINDER = "agenda_reminder"
  MEETING_REMINDER = "meeting_reminder"

  AGENDA_REMINDER_INTERVAL = 2.days
  MEETING_REMINDER_INTERVAL = 10.minutes

  def to_liquid
    @cab_agenda_drop ||= Change::CabAgendaDrop.new self
  end
end
