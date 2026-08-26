# frozen_string_literal: true
module Channel
  module Internal
    module DevopsChannelConstants
      MODULE_MAPPING = {
        change: :itil_changes
      }.with_indifferent_access.freeze

      ALLOWED_ACTIONS = %w[associate disassociate].freeze
      ALLOWED_ENTITIES = %w[work_item pull_request pipeline_run].freeze

      CALLBACK_PERMITTED_FIELDS = [:id, :module, :applied_action, :applied_entity, :data].freeze
      ORIGINAL_USER_HEADER = 'original-user'
    end
  end
end
