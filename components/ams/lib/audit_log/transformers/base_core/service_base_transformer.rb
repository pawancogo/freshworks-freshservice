# frozen_string_literal: true

require 'set'

module AuditLog
  module Transformers
    module BaseCore
      class ServiceBaseTransformer
        def initialize(entry, options = {})
          @entry = entry
          @model_properties = @entry.dig(:content, :properties) || {}
          @model_changes = @entry.dig(:content, :changes) || {}
          @keys = Set.new
        end

        def transform_description
          update
        end

        def object_name
          model_properties[:label].presence
        end

        def root_object_id
          model_properties[:id]
        end

        def workspace_name
          model_properties[:workspace_display_name]
        end

        VALID_ATTRIBUTE_NAME = /\A[a-z_][a-z0-9_]*\z/i
        private_constant :VALID_ATTRIBUTE_NAME

        def generate_humanized_changes(action_type)
          humanized_changes = []
          humanized_changes << base_description(action_type)

          model_changes.each do |attribute, state_change|
            handler = "#{attribute}_#{action_type}"
            next unless respond_to?(handler, true)
            send(handler, humanized_changes, state_change)
          end

          humanized_changes.compact
        end

        private

        attr_reader :model_properties, :model_changes, :keys

        def base_description(_action_type)
          nil
        end

        def update
          generate_humanized_changes('update')
        end
      end
    end
  end
end
