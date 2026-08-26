class Itil::ChangeReason < ApplicationRecord

  self.table_name = "itil_change_reasons"
  
  include Itil::ChangePlanning
  include ::SearchConcerns::EsIndex

  def name
    :change_reason
  end

  private
    def activity_new
      :"change_reason.new_reason"
    end

    def activity_delete
      :"change_reason.deleted"      
    end
end
