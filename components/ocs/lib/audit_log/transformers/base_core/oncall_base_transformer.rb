# frozen_string_literal: true
module AuditLog
  module Transformers
    module BaseCore
      class OncallBaseTransformer
        def initialize(entity)
          @model_properties = entity[:content][:properties]
          @model_changes = entity[:content][:changes]
          @action = entity[:action]
          @actor = entity[:actor]
          @keys = Set.new
        end

        def transform_description
          send("#{action}")
        end

        def object_name
          model_properties[:schedule_name]
        end

        def root_object_id
          model_properties[:schedule_id]
        end

        def workspace_name
          model_properties[:workspace_display_name]
        end

        def generate_humanized_changes(action_type)
          humanized_changes = []
          humanized_changes << base_description(action_type)
          (model_changes || {}).map do |attribute, state_change|
            next unless respond_to?("#{attribute}_#{action_type}", true)
            send("#{attribute}_#{action_type}", humanized_changes, state_change)
          end
          humanized_changes
        end
      end
    end
  end
end
