# frozen_string_literal: true

module Karafka
  module TaskManagement
    module Constants
      CHECKLIST_PAYLOAD_TYPES = %w[
        checklist_template_mapping_create
        checklist_template_mapping_update
        checklist_template_mapping_destroy
      ].freeze
    end
  end
end
