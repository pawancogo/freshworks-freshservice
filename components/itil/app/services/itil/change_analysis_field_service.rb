# frozen_string_literal: true
module Itil
  class ChangeAnalysisFieldService < ChangeFieldService
    private

    def fetch_module_type
      :change_planning
    end

    def model_datasource
      Itil::ChangeAnalysisField
    end
  end
end
