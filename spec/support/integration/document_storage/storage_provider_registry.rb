# frozen_string_literal: true

# Re-export the central registry for integration specs.
# Canonical list lives in spec/support/document_storage_provider_registry.rb
# so both controller and request specs use the same providers.
#
require_relative '../../document_storage_provider_registry'

module Integration
  module DocumentStorage
    module StorageProviderRegistry
      def self.all
        DocumentStorageProviderRegistry.all
      end

      def self.invalid_provider_example
        DocumentStorageProviderRegistry.invalid_provider_example
      end
    end
  end
end
