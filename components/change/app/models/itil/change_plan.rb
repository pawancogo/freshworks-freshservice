class Itil::ChangePlan < ApplicationRecord

  self.table_name = "itil_change_plans"

  include Itil::ChangePlanning
  include ::SearchConcerns::EsIndex

  def name
    :change_plan
  end

  private
    def activity_new
      :"rollout_plan.new_plan"
    end

    def activity_delete
      :"rollout_plan.deleted"      
    end
end
