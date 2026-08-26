class Itil::ItTaskStates < ApplicationRecord
  self.table_name = 'itil_task_states'
  self.primary_key = :id
  belongs_to_account
  belongs_to :task, class_name: 'Itil::ItTask', foreign_key: 'itil_task_id', inverse_of: :task_state
  belongs_to :ola_policy, class_name: 'Helpdesk::OlaPolicy'

  def business_hrs_calculation(from_time, to_time, business_calendar)
    Time.zone.parse(from_time.to_s).business_time_until(Time.zone.parse(to_time.to_s),business_calendar)
  end

  def ola_timer_stopped
    ola_timer_stopped_at.present?
  end
end