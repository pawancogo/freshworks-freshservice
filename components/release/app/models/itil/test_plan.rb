class Itil::TestPlan < ApplicationRecord

  self.table_name = "itil_test_plans"

  include Release::ReleasePlanning
  include ::SearchConcerns::EsIndex

  def name
    :test_plan
  end

  private
    def activity_new
      :"test_plan.new_plan"
    end

    def activity_delete
      :"test_plan.deleted"      
    end

end
