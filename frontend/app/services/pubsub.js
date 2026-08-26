/**
 * You might probably not need this. You should use this only if the trigger and subscriber are very far apart in the component tree.
 * Otherwise use closure actions.
 * Overuse of pubsub will cause unpredictable execution flows.
 */


import Service from '@ember/service'; 
import Evented from '@ember/object/evented';
import WHITELISTED_EVENTS from 'freshservice/constants/whitelisted-events'; 

/**
 * Pubsub service class extends Ember's Service and Evented mixin to enable
 * a publish-subscribe mechanism for event handling in the application.
 * 
 * The Evented mixin allows objects to trigger and listen for events.
 * For more information, refer: https://api.emberjs.com/ember/3.28/classes/Evented
 */
export default class Pubsub extends Service.extend(Evented) {
  
  constructor() {
    super(...arguments);
    this.eventCallbackMap = new Map();
  }

  /**
   * Checks if the event is part of the whitelisted events.
   * 
   * Logs an error message if the event is not whitelisted.
   * 
   * @param {string} eventName 
   * @returns {boolean} - Returns true if the event is whitelisted.
   * @throws {Error} - Logs an error message if the event is not whitelisted.
   */
  _isWhitelisted(eventName) {
    if (!WHITELISTED_EVENTS.has(eventName)) {
      console.error(`${eventName} is not whitelisted. Add it in app/constants/whitelisted-events.js`);
      return false;
    }
    return true;
  }

  /**
   * Sets up the event subscription by checking if the event is whitelisted,
   * and then adds the event and its callback to the eventCallbackMap.
   * 
   * @param {string} eventName
   * @param {function} callback - The callback function to execute when the event is triggered.
   * @param {boolean} Tells if the setup is done or not.
   */
  _setupSubscribe(eventName, callback) {
    if (!this._isWhitelisted(eventName)) {
      return false;
    }
    this.eventCallbackMap.set(eventName, callback);
    return true;
  }

  /**
   * Subscribes to an event.
   * 
   * @param {string} eventName
   * @param {function} callback - The callback function to execute when the event is triggered.
   */
  subscribe(eventName, callback) {
    this._setupSubscribe(eventName, callback) && this.on(eventName, callback);
  }

  /**
   * Subscribes to an event that will be triggered only once.
   * After the first invocation, the event handler will automatically be removed.
   * 
   * @param {string} eventName
   * @param {function} callback - The callback function to execute when the event is triggered.
   */
  subscribeOnce(eventName, callback) {
    this._setupSubscribe(eventName, callback) && this.one(eventName, callback);
  }

  /**
   * Unsubscribes from an event by removing the event handler and deleting it from eventCallbackMap.
   * @param {string} eventName - The name of the event to unsubscribe from.
   */
  unsubscribe(eventName) {
    if (this.eventCallbackMap.has(eventName)) {
      // Ensure that the event is still subscribed before offing it. Not doing this will throw an error.
      this.has(eventName) && this.off(eventName, this.eventCallbackMap.get(eventName)); 
      this.eventCallbackMap.delete(eventName);
    }
  }
}