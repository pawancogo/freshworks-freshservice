# frozen_string_literal: true
module Itil
  class ReleaseFieldService < ChangeFieldService
    private

    def fetch_module_type
      :release
    end

    def model_datasource
      Itil::ReleaseField
    end
  end
end
