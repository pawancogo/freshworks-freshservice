# frozen_string_literal: true

module Blueprinter
  # Extension module for Blueprinter::Configuration to add safe collection rendering support
  module ConfigurationExtension
    def initialize
      super
      @safe_collection_rendering = false  # Safe default
      @collection_error_handler = nil     # Will use default if not set
    end
  end
end
