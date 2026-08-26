# frozen_string_literal: true

# Central registry of document storage provider names for backend tests.
#
# **Plug and play:** To support a new storage provider (e.g. Box, Google Drive), you only:
#   1. Add the provider's extension ID to config/marketplace.yml under mkp_extension_ids.
#   2. Add the provider key to DOCUMENT_STORAGE_PROVIDERS below (one line).
# No new spec files or test code—all integration and component specs loop over .all
# and run for every provider in the registry automatically.
#
# See: spec/support/integration/document_storage/README.md (quick start)
# See: spec/integration/document_storage/FUNCTIONAL_TEST_COVERAGE.md (checklist)
#
module DocumentStorageProviderRegistry
  # Single source of truth for "which storage providers do we test?"
  # Add one line per provider; each must exist in config/marketplace.yml (mkp_extension_ids).
  # Example future keys: box_document — add to this array and to marketplace.yml when enabled.
  DOCUMENT_STORAGE_PROVIDERS = %w[
    sharepoint_document
  ].freeze

  def self.all
    DOCUMENT_STORAGE_PROVIDERS
  end

  def self.valid_provider?(name)
    all.include?(name.to_s)
  end

  def self.invalid_provider_example
    'invalid_storage_provider_xyz'
  end

  # Extension ID from config; supports string or symbol keys. Returns nil if provider not in config.
  def self.app_id_for(provider_name)
    return nil unless defined?(MarketplaceConfig::MKP_EXTENSION_IDS)
    ids = MarketplaceConfig::MKP_EXTENSION_IDS
    return nil unless ids.is_a?(Hash)
    id = ids[provider_name] || ids[provider_name.to_s] || ids[provider_name.to_sym]
    id.presence
  end
end
