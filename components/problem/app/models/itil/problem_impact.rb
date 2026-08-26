class Itil::ProblemImpact < ApplicationRecord

  self.table_name = "itil_problem_impacts"

  include ::SearchConcerns::EsIndex
  include Problem::ProblemPlanning

  def name
    :problem_impact
  end

  private
    def activity_new
      :"problem_impact.new_impact"
    end

    def activity_delete
      :"problem_impact.deleted"      
    end

end
