class Itil::ProblemCause < ApplicationRecord

  self.table_name = "itil_problem_causes"

  include ::SearchConcerns::EsIndex
  include Problem::ProblemPlanning

  def name
    :problem_cause
  end

  private
    def activity_new
      :"problem_cause.new_cause"
    end

    def activity_delete
      :"problem_cause.deleted"      
    end

end
