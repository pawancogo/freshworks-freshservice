class Itil::ChangeState < ApplicationRecord
  self.table_name = "itil_change_states"
  self.primary_key = :id
	
  belongs_to_account
	belongs_to :change , :class_name =>'Itil::Change'#, :foreign_key =>'change_id'

  CHANGE_LIST_VIEW_STATES = { :created_at => "created_at",
                              :planning_at => "planning_at",
                              :approval_at => "approval_at",
                              :pending_release_at => "pending_release_at",
                              :pending_review_at => "pending_review_at",
                              :closed_at => "closed_at"
                            }

  def current_state
    return CHANGE_LIST_VIEW_STATES[:closed_at] if closed_at
    return CHANGE_LIST_VIEW_STATES[:pending_review_at] if pending_review_at
    return CHANGE_LIST_VIEW_STATES[:pending_release_at] if pending_release_at
    return CHANGE_LIST_VIEW_STATES[:approval_at] if approval_at
    return CHANGE_LIST_VIEW_STATES[:planning_at] if planning_at
    return CHANGE_LIST_VIEW_STATES[:created_at]
  end

  def set_resolution_time_by_bhrs
    return unless closed_at
    time = created_at || Time.zone.now
    BusinessCalendar.execute(self.change.group) {
      default_group = change.group if change
      business_calendar_config = Group.default_business_calendar(default_group)
      self.resolution_time_by_bhrs = Time.zone.parse(time.to_s).
                          business_time_until(Time.zone.parse(closed_at.to_s),business_calendar_config)
    }
  end

end
