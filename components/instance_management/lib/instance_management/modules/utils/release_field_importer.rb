# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class ReleaseFieldImporter < ChangeFieldImporter
        private

        def create_itil_field
          Itil::ReleaseFieldService.new(field_details).create_field
        end

        def module_type
          :release
        end
      end
    end
  end
end
