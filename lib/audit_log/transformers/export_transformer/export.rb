# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class Export
        attr_accessor :entry, :options
        def initialize(entry, options = {})
          @entry = entry
          @options = options
        end

        def transform
          transformer_class = ExportRegistry.get_export_transformer_class(entry[:content][:properties][:source])
          raise "No transformer found for the given source: #{entry[:content][:properties][:source]}" if transformer_class.nil?
          transformer = transformer_class.new(entry, options)
          transformer.transform
        end
      end
    end
  end
end
