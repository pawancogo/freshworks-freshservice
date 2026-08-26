class Itil::ProblemState < ApplicationRecord
  self.table_name = "itil_problem_states"
  self.primary_key = :id
	
  belongs_to_account
	belongs_to :problem , :class_name =>'Itil::Problem',:foreign_key =>'problem_id'

  PROBLEM_LIST_VIEW_STATES = { :created_at => "created_at", :closed_at => "closed_at", 
    													:change_requested_at => "change_requested_at"
    												}

  def current_state
    return PROBLEM_LIST_VIEW_STATES[:closed_at] if closed_at
    return PROBLEM_LIST_VIEW_STATES[:change_requested_at] if change_requested_at
    return PROBLEM_LIST_VIEW_STATES[:created_at]
  end

end
