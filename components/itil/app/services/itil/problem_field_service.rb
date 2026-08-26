# frozen_string_literal: true
module Itil
  class ProblemFieldService < ChangeFieldService
    private

    def fetch_module_type
      :problem
    end

    def model_datasource
      Itil::ProblemField
    end
  end
end
