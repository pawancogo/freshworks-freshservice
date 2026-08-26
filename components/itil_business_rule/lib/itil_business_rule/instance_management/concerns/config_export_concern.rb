# frozen_string_literal: true
module ItilBusinessRule
  module InstanceManagement
    module Concerns
      module ConfigExportConcern
        extend ActiveSupport::Concern

        def export
          ItilBusinessRule::ConfigBlueprint.render_as_hash(model, view: :config_export)
        end
      end
    end
  end
end
