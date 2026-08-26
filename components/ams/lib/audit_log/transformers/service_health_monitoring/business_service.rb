# frozen_string_literal: true

module AuditLog
  module Transformers
    module ServiceHealthMonitoring
      class BusinessService < AuditLog::Transformers::Base
        TYPE_VS_TRANSFORMER = {
          'service_health' => ServiceHealthStatusTransformer
        }.freeze

        def initialize(entry, options = {})
          super
          normalize_action!
          @transformer = transformer_class_for_model&.new(@entry)
        end

        def transform_description
          return if @transformer.blank?
          transformer.transform_description
        end

        def object_name(_properties)
          transformer.object_name
        end

        def audit_object_id
          transformer.root_object_id
        end

        def workspace_name(_properties)
          transformer.workspace_name || super
        end

        private

        attr_reader :transformer

        def transformer_class_for_model
          TYPE_VS_TRANSFORMER[model_name]
        end

        def model_name
          @entry.dig(:content, :type).to_s
        end

        def normalize_action!
          @action = @entry.dig(:action)
        end
      end
    end
  end
end
