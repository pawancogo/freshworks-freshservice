class Itil::BuildPlan < ApplicationRecord

  self.table_name = "itil_build_plans"

  include Release::ReleasePlanning
  include ::SearchConcerns::EsIndex

  def name
    :build_plan
  end

  private
    def activity_new
      :"build_plan.new_plan"
    end

    def activity_delete
      :"build_plan.deleted"      
    end
end
