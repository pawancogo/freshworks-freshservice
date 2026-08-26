class Itil::ReleaseState < ApplicationRecord
  self.table_name = "itil_release_states"
  self.primary_key = :id
	
  belongs_to_account
  belongs_to :release , :class_name =>'Itil::Release', :foreign_key =>'release_id'

  RELEASE_LIST_VIEW_STATES = { :created_at => "created_at", 
                               :onhold_at => "onhold_at",
                               :inprogress_at => "inprogress_at",
                               :incomplete_at => "incomplete_at",
                               :completed_at => "completed_at"
    												}

  def current_state
    return RELEASE_LIST_VIEW_STATES[:completed_at] if completed_at
    return RELEASE_LIST_VIEW_STATES[:incomplete_at] if incomplete_at
    return RELEASE_LIST_VIEW_STATES[:inprogress_at] if inprogress_at
    return RELEASE_LIST_VIEW_STATES[:onhold_at] if onhold_at
    return RELEASE_LIST_VIEW_STATES[:created_at]
  end
end
