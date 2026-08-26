class Itil::ChangeAnalysisPlan < ApplicationRecord
  self.table_name = "itil_change_analysis_plans"
  self.primary_key = :id

  include Itil::ChangePlanning

  def name
    Account.current.change_planning_fields_from_cache.detect{|field| field.id.eql?(field_id)}.name
  end

  def field_display_name
    name.split('_')[0..-2].join('_')
  end

  private
  def activity_new
    :"#{name}.new_plan"
  end

  def activity_delete
    :"#{name}.deleted"
  end

end