# frozen_string_literal: true

# Extend Blueprinter configuration to support safe collection rendering
Rails.application.reloader.to_prepare do
Blueprinter::Configuration.class_eval do
  attr_accessor :safe_collection_rendering, :collection_error_handler
  prepend Blueprinter::ConfigurationExtension
end

Blueprinter.configure do |config|
  config.generator = Yajl::Encoder
  config.method = :encode
  config.sort_fields_by = :definition
  config.association_default = {}
  config.safe_collection_rendering = false  # App-wide default: disabled

  # ITILDesk-specific batch error handler with account context and NewRelic reporting
  config.collection_error_handler = Blueprinter::BatchErrorHandler
end

# Use the FreshserviceSDK's MSP blueprinter extension
Blueprinter::Field.prepend FreshserviceSdk::Msp::Blueprinter::FieldExtension
end
