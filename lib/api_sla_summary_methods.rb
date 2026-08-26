# frozen_string_literal: true
module ApiSlaSummaryMethods
  PROCESSED_APPROVAL_STATUSES = [:approved, :rejected, :cancelled, :peer_responded].freeze

  def ticket_resolution_time_taken?
    !active? && created_at > '2015-10-10'.to_date && import_id.nil?
  end

  def resolution_time_taken?(mod = :change)
    Account.current.safe_send("#{mod}_sla_policy_enabled?") && due_by.present? && closed?
  end

  def resolution_hours_in_words
    hh, mm, _ss = resolution_time_bhrs.split(':').map(&:to_i)
    return I18n.t('ticket.resolution_hours_immediately') if hh < 1 && mm < 1
    time_string = (hh > 0) ? "#{hh}hr#{ (hh > 1) ? 's' : '' } " : ''
    time_string += "#{mm}min#{ (mm > 1) ? 's' : '' }" if mm > 0
    time_string
  end

  def resolution_status_label
    resolved_at.nil? ? '' : ((resolved_at < due_by) ? 'on_time' : 'late')
  end
end
