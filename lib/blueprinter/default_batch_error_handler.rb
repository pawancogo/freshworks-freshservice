# frozen_string_literal: true

module Blueprinter
  # Default batch error handler for SafeCollectionRendering
  #
  # This class provides basic error handling functionality that can be extended
  # by application-specific handlers. It handles the creation of batch errors,
  # context building, and basic logging.
  #
  # Usage:
  #   config.collection_error_handler = Blueprinter::DefaultBatchErrorHandler
  #
  # Or extend for custom behavior:
  #   class MyErrorHandler < Blueprinter::DefaultBatchErrorHandler
  #     def call
  #       super
  #       # Add custom logic here
  #     end
  #   end
  class DefaultBatchErrorHandler
    attr_reader :failed_items, :model_name, :successful_count, :blueprint_class

    def self.call(failed_items, model_name, successful_count, blueprint_class = nil)
      new(failed_items, model_name, successful_count, blueprint_class).call
    end

    def initialize(failed_items, model_name, successful_count, blueprint_class = nil)
      @failed_items = failed_items
      @model_name = model_name
      @successful_count = successful_count
      @blueprint_class = blueprint_class
    end

    def call
      return if failed_items.empty?

      log_batch_error
      report_to_monitoring
    end

    private

    def total_count
      @total_count ||= failed_count + successful_count
    end

    def failed_count
      @failed_count ||= failed_items.size
    end

    def failed_ids
      @failed_ids ||= failed_items.map { |item| item[:item_id] }
    end

    def batch_error
      @batch_error ||= create_batch_error
    end

    def batch_context
      @batch_context ||= build_batch_context
    end

    def create_batch_error
      error_messages = failed_items.map { |item| "ID #{item[:item_id]}: #{item[:error].message}" }
      model = model_name || 'Record'
      StandardError.new("Batch serialization failed for #{failed_count}/#{total_count} #{model} items. Errors: #{error_messages.join('; ')}")
    end

    def build_batch_context
      {
        model_name: model_name || 'Record',
        failed_count: failed_count,
        successful_count: successful_count,
        total_count: total_count,
        failed_ids: failed_ids,
        blueprint_class: blueprint_class&.name || 'Unknown'
      }
    end

    def log_batch_error
      model = model_name || 'Record'
      Rails.logger.error("#{model} batch serialization failed: #{failed_count}/#{total_count} items")
      Rails.logger.error("Failed IDs: #{failed_ids.inspect}")
      Rails.logger.error("Error summary: #{batch_error.message}")
    end

    def report_to_monitoring
      # Override in subclasses for specific monitoring integrations
      # Base implementation does nothing
    end
  end
end
