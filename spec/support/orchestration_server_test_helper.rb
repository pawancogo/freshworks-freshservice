# frozen_string_literal: true
module OrchestrationServerTestHelper
  CREATE_RESP_KEYS = %w(secret_key name description flint_uid username)
  SHOW_RESP_KEYS = %w(flintUid version dateCreated lastUpdated deleted status isEnabled identifier baseTag createdBy updatedBy systemLevel assignedOrganizationId flintClass tenantId id fwOrganizationId name description username tenantDomain state countPendingMessages latitude longitude accountId orgFlintUid secret_key)
  REGEN_RESP_KEYS = %w(secret_key name username)
  INDEX_RESP_KEYS = %w(flintUid version dateCreated lastUpdated deleted status isEnabled identifier baseTag createdBy updatedBy systemLevel assignedOrganizationId flintClass tenantId id fwOrganizationId name description username tenantDomain state countPendingMessages latitude longitude accountId connectionStatus)
  UNIQUE_VALIDATION_MSG = 'orchestration_server_name_should_be_unique'
end
