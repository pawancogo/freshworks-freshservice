class Itil::ProblemSymptom < ApplicationRecord

  self.table_name = "itil_problem_symptoms"

  include ::SearchConcerns::EsIndex
  include Problem::ProblemPlanning

  def name
    :problem_symptom
  end

  private
    def activity_new
      :"problem_symptom.new_symptom"
    end

    def activity_delete
      :"problem_symptom.deleted"      
    end

end
