# frozen_string_literal: true
module Itil
  module Search
    module Constants
      ITIL_MODULES = [
        { class_name: 'Itil::Status', write_name: 'ITIL_STATUS' }
      ].deep_freeze

      ITIL_STATUS_WRITE = [
        { module: :itil_changes, attribute: :change_status },
        { module: :releases, attribute: :release_status }
      ].deep_freeze
    end
  end
end
