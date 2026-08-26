# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class ChangeAnalysisFieldImporter < ChangeFieldImporter
        private

        def create_itil_field
          Itil::ChangeAnalysisFieldService.new(field_details).create_field
        end

        def module_type
          :change_planning
        end

        def fetch_position(pos)
          pos
        end
      end
    end
  end
end
