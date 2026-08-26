window.D42WorkflowUtils = (function() {
    'use strict';
    /**
     * TODO: [Flag Cleanup - itam_powered_from_device42]
     *
     * Remove all checks related to `associated_asset_ids`.
     * Going forward, only Device42-specific association fields should be used:
     *   - associated_d42_asset_ids
     *   - associated_d42_device_ids
     *   - associated_d42_resource_ids
     *   - associated_d42_business_service_ids
     *   - impacted_d42_business_service_ids
     *
     * Ensure no legacy `associated_asset_ids` references remain once this flag is fully cleaned up.
     */
    const isAssociatedAssetAutocompleteField = function(fieldName) {
        return window.isWaasAssetWorkflowEnabled && D42_CONSTANTS.ASSOCIATED_ASSSET_D42_FIELDS.includes(fieldName);
    };
    
    return {
        isAssociatedAssetAutocompleteField
    };
})();