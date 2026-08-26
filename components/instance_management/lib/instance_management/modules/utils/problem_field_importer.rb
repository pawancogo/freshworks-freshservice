# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class ProblemFieldImporter < ChangeFieldImporter
        private

        def create_itil_field
          Itil::ProblemFieldService.new(field_details).create_field
        end

        def module_type
          :problem
        end
      end
    end
  end
end
