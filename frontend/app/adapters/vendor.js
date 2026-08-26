import ApplicationAdapter from './application';
import window from 'ember-window-mock';
import { inject as service } from '@ember/service';

/**
 * Vendor Adapter
 * 
 * Handles vendor model API calls with conditional logic to route to either
 * Freshservice API or Device42 API based on feature flags and context.
 * 
 * This adapter abstracts the CRUD operations for vendor models and provides
 * a clean interface for the vendor model to work with different backend APIs.
 */
export default class VendorAdapter extends ApplicationAdapter {

  @service router;
  @service currentAccount;

    /**
   * Checks if the request is for a D42 vendor API
   * 
   * @param {Object} requestData - The request data object
   * @returns {boolean} True if this is a D42 vendor request
   */


    get isD42Enabled () {
      return this.currentAccount.hasTempFeature('itam_powered_from_device42');
    }
    
    get isPurchaseOrdersContext () {
      const currentModule = this.router?.currentRouteName?.split('.')[0];
      const currentURL = window.location.pathname;
      return currentModule === 'purchase_orders' || currentURL.includes('/purchase_orders');
    }


  /**
   * Determines the appropriate URL for finding a vendor record
   * 
   * @param {string} id - The vendor ID
   * @param {string} modelName - The model name (should be 'vendor')
   * @param {Object} snapshot - The model snapshot
   * @returns {string} The URL for the vendor API call
   */
  urlForFindRecord(id, modelName, snapshot) {
    
    // Route to D42 API if feature is enabled and we're in purchase orders context
    //TO DO: remove this once D42 is fully deployed and used for all modules
    if (this.isD42Enabled && this.isPurchaseOrdersContext) {
      return `/api/_/itam/1.0/vendors/${id}`;
    }
    
    // Default to Freshservice API
    return super.urlForFindRecord(id, modelName, snapshot);
  }


  /**
   * Handles the response from the vendor API
   * Transforms D42 responses to match ActiveModelSerializer expectations
   * 
   * @param {number} status - HTTP status code
   * @param {Object} headers - Response headers
   * @param {Object} payload - Response payload
   * @param {Object} requestData - Request data
   * @returns {Object} The processed response
   */
  handleResponse(status, headers, payload, requestData) {
    // Transform D42 vendor response to match ActiveModelSerializer expectations
    if (this.isD42Enabled && this.isPurchaseOrdersContext && payload?.vendor_id) {
      // ActiveModelSerializer expects: { "vendor": { "id": "2", "name": "...", ... } }
      // But D42 returns flat: { "vendor_id": 2, "name": "...", ... }
      
      const vendorData = {
        ...payload,
        id: String(payload.vendor_id), // Ember Data expects string ID
      };
      
      // Wrap in the structure ActiveModelSerializer expects
      Object.keys(payload).forEach(key => delete payload[key]);
      payload.vendor = vendorData;
    }

    // Delegate to parent adapter for other response handling
    return super.handleResponse(status, headers, payload, requestData);
  }
}
