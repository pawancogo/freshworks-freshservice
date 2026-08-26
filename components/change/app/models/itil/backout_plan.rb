class Itil::BackoutPlan < ApplicationRecord

  self.table_name = "itil_backout_plans"

  include Itil::ChangePlanning
  include ::SearchConcerns::EsIndex

  def name
    :backout_plan
  end

  private
    def activity_new
      :"backout_plan.new_plan"
    end

    def activity_delete
      :"backout_plan.deleted"      
    end
end
