# frozen_string_literal: true
module AuditLog
  module Transformers
    module ReferenceForm
      class SharedField
        attr_accessor :entry, :options
        def initialize(entry, options = {})
          @entry = entry
          @options = options
        end

        def transform
          transformer_class = SharedFieldRegistry.get_module_transformer_class(entry[:content][:properties][:module_id])
          raise "No transformer found for the given module id: #{entry[:content][:properties][:module_id]}" if transformer_class.nil?
          transformer = transformer_class.new(entry, options)
          transformer.transform
        end
      end
    end
  end
end
