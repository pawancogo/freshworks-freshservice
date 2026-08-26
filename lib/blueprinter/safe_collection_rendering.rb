# frozen_string_literal: true

module Blueprinter
  # Extension for Blueprinter to handle collection rendering with error resilience
  # This module overrides prepare_data to catch serialization errors and skip problematic records
  # instead of crashing the entire collection rendering.
  #
  # Can be used with any Blueprint class to provide safe collection rendering.
  #
  # Configuration:
  # - safe_collection_rendering: Enable/disable safe rendering (app-level, blueprint-level, runtime)
  # - collection_error_handler: Proc to handle batch serialization errors
  #   Signature: ->(batch_error, nil, batch_context) { ... }
  #   Called once per collection with summary of all failures
  #   batch_context includes: failed_count, successful_count, total_count, failed_ids
  #
  # Usage:
  #   class MyBlueprint < Blueprinter::Base
  #     prepend Blueprinter::SafeCollectionRendering
  #     # ... blueprint definition
  #   end
  #
  #   MyBlueprint.render(collection, safe_rendering: true)
  module SafeCollectionRendering
    def self.prepended(base)
      base.singleton_class.prepend(ClassMethods)
    end

    module ClassMethods
      def prepare_data(object, view_name, local_options)
        is_array = array_like_check?(object)
        safe_enabled = safe_rendering_enabled?(local_options)

        if is_array && safe_enabled
          process_collection_safely(object, view_name, local_options)
        else
          # For single objects OR when safe rendering is disabled, use original behavior
          super(object, view_name, local_options)
        end
      end

      private

      def array_like_check?(object)
        object.is_a?(Array) || (defined?(ActiveRecord::Relation) && object.is_a?(ActiveRecord::Relation))
      end

      def process_collection_safely(object, view_name, local_options)
        safe_data = []
        failed_items = []
        model_name = nil

        object.each do |item|
          model_name ||= capture_model_name(item)
          process_item_safely(item, view_name, local_options, safe_data, failed_items)
        end

        # Invokes error handler if configured considering failed items are present.
        invoke_error_handler(failed_items, model_name, safe_data.size) if failed_items.any?

        safe_data
      end

      def process_item_safely(item, view_name, local_options, safe_data, failed_items)
        item_data = object_to_hash(item, view_name: view_name, local_options: local_options)
        safe_data << item_data
      rescue => e
        # Collect failed item info for batch processing
        item_id = item.respond_to?(:id) ? item.id : 'unknown'
        failed_items << { item_id: item_id, error: e, item: item }
      end

      def capture_model_name(item)
        item.respond_to?(:class) ? item.class.name : nil
      end

      def invoke_error_handler(failed_items, model_name, successful_count)
        # Use configurable error handler with raw failed items
        error_handler = get_error_handler
        return unless error_handler

        # Call error handler with raw failed items data
        # Wrap in rescue to prevent error handler failures from propagating
        begin
          error_handler.call(failed_items, model_name, successful_count, self)
        rescue => e
          Rails.logger.error("SafeCollectionRendering: Error handler failed - #{e.class}: #{e.message}")
          Rails.logger.error("Original failed items count: #{failed_items.size}")
        end
      end

      def safe_rendering_enabled?(local_options)
        # 1. Runtime option (highest priority)
        return local_options[:safe_rendering] if local_options.key?(:safe_rendering)

        # 2. Blueprint-level config (medium priority)
        if respond_to?(:configuration) && configuration&.respond_to?(:safe_collection_rendering)
          blueprint_config = configuration.safe_collection_rendering
          return blueprint_config unless blueprint_config.nil?
        end

        # 3. App-level config (low priority)
        if Blueprinter.configuration.respond_to?(:safe_collection_rendering)
          app_config = Blueprinter.configuration.safe_collection_rendering
          return app_config unless app_config.nil?
        end

        # 4. Safe default (lowest priority)
        false
      end

      def get_error_handler
        # 1. Blueprint-level error handler (highest priority)
        if respond_to?(:configuration) && configuration&.respond_to?(:collection_error_handler)
          blueprint_handler = configuration.collection_error_handler
          return blueprint_handler if blueprint_handler
        end

        # 2. App-level error handler (fallback)
        return nil unless Blueprinter.configuration.respond_to?(:collection_error_handler)

        app_handler = Blueprinter.configuration.collection_error_handler
        return app_handler if app_handler
      end
    end
  end
end
