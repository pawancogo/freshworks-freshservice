class Itil::ChangeImpact < ApplicationRecord

  self.table_name = "itil_change_impacts"

  include Itil::ChangePlanning
  include ::SearchConcerns::EsIndex

  def name
    :change_impact
  end

  private
    def activity_new
      :"change_impact.new_impact"
    end

    def activity_delete
      :"change_impact.deleted"
    end
end
