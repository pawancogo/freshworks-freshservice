import Service, { inject as service } from '@ember/service';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

/**
 * UrlFactoryService
 * 
 * A service responsible for generating user URLs throughout the application.
 * Provides consistent URL generation for user profiles in ITSM mode, with MSP extensions available.
 * 
 * @class UrlFactoryService
 * @extends Service
 */
export default class UrlFactoryService extends Service {
  @service router;

  /**
   * Generates a user link for the given user ID.
   * 
   * Base implementation only uses userId and always returns direct user profile links.
   * Additional parameters are maintained for MSP extension compatibility.
   * 
   * @param {string|number} userId - The ID of the user (only parameter used in base implementation)
   * @returns {string} The generated user profile link URL or '#' if no userId provided
   */
  @extendForMSP(EXTENSION_TYPE.PARENT)
  // eslint-disable-next-line no-unused-vars
  getUserLink(userId, _workspaceId, _isHelpdeskAgent) {
    // Return '#' if no userId is provided (null, undefined, empty string, or boolean)
    if (userId == null || userId === '' || userId === false) {
      return '#';
    }
    
    // Base implementation only uses userId - always return user profile link
    return `/users/${userId}`;
  }
}
