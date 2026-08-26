import UrlFactory from 'freshservice/services/url-factory';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

/**
 * MSPUrlFactoryService
 * 
 * MSP-specific extension of the UrlFactoryService that provides custom URL generation
 * behavior for Managed Service Provider mode. This service overrides base functionality
 * to support client-specific routing and user link generation.
 * 
 * @class MSPUrlFactoryService
 * @extends UrlFactoryService
 */
export default class MSPUrlFactoryService extends UrlFactory {
  
  /**
   * MSP-specific override for getUserLink method.
   * 
   * In MSP mode, external users (non-helpdesk agents) should link to client contact pages
   * instead of direct user profile pages. This maintains client data isolation and provides
   * proper navigation context within the MSP workspace structure.
   * 
   * @param {string|number} userId - The ID of the user
   * @param {string|number} workspaceId - The ID of the workspace/client
   * @param {boolean} isHelpdeskAgent - Whether the user is a helpdesk agent (defaults to false)
   * @param {boolean} isPrimaryContactColumn - Whether this is for a primary contact column
   * @returns {string|null} The generated link URL, '#' if no userId provided, or null for primary contact columns
   */
  @extendForMSP(EXTENSION_TYPE.CHILD)
  getUserLink(userId, workspaceId, isHelpdeskAgent = false, isPrimaryContactColumn = false) {
    // Return '#' if no userId is provided (null, undefined, empty string, or boolean)
    if (userId == null || userId === '' || userId === false) {
      return '#';
    }
    
    // Return null for primary contact columns
    if (isPrimaryContactColumn) {
      return null;
    }

    // For contacts in MSP mode, link to client contact page
    if (!isHelpdeskAgent && workspaceId) {
      const options = {
        queryParams: {
          current_tab: 'contacts',
          selected_item: userId,
        },
      };
      return this.router.urlFor('clients.show', workspaceId, options);
    }

    return super.getUserLink(userId);
  }
}
