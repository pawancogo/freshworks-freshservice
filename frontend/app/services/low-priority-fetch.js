import FetchService from './fetch';

/**
 * RequestQueue - Limits concurrent HTTP requests
 * 
 * This queue prevents too many API calls from running simultaneously,
 * which would monopolize browser HTTP connections and block user interactions.
 * 
 * Since our infrastructure uses HTTP 1.1, browsers enforce a 6 connection limit
 * per domain. Using concurrency of 3 reserves half the connections for critical
 * user actions (uploads, searches, saves) while allowing low-priority requests
 * to run in parallel without blocking the UI.
 */
class RequestQueue {
  constructor(concurrency = 3) {
    this.concurrency = concurrency;
    this.running = 0;
    this.queue = [];
  }

  /**
   * Add an API request to the queue
   * @param {Function} apiCall - Function that returns a fetch Promise
   * @returns {Promise} - Resolves with API response
   */
  add(apiCall) {
    return new Promise((resolve, reject) => {
      this.queue.push({ apiCall, resolve, reject });
      this._processQueue();
    });
  }

  /**
   * Internal method to process queued requests
   * Executes requests up to the concurrency limit
   */
  _processQueue() {
    // Don't start new requests if at concurrency limit
    if (this.running >= this.concurrency) {
      return;
    }
    
    // Don't start if queue is empty
    if (this.queue.length === 0) {
      return;
    }

    // Get next request from queue
    const { apiCall, resolve, reject } = this.queue.shift();
    this.running++;

    // Execute API request
    Promise.resolve(apiCall())
      .then(resolve)
      .catch(reject)
      .finally(() => {
        this.running--;
        this._processQueue(); // Process next request in queue
      });
  }
}

/**
 * LowPriorityFetchService
 * 
 * Extends FetchService with request queuing to limit concurrent API calls.
 * This prevents low-priority background requests (like formula evaluations,
 * bulk operations, etc.) from monopolizing browser connections and blocking
 * critical user actions.
 * 
 * All requests made through this service are automatically queued with a
 * concurrency limit of 3, reserving half of HTTP 1.1's 6 connections for
 * high-priority user interactions.
 * 
 * Usage:
 *   @service lowPriorityFetch;
 *   
 *   this.lowPriorityFetch.request(url, options).then(response => {
 *     // Handle response
 *   });
 */
export default class LowPriorityFetchService extends FetchService {
  constructor() {
    super(...arguments);
    this.requestQueue = new RequestQueue(3);
  }

  /**
   * Make a queued HTTP request
   * Wraps the parent FetchService.request() method with concurrency limiting
   * 
   * @param {String} url - API endpoint
   * @param {Object} options - Fetch options (method, headers, body, etc.)
   * @param {Boolean} isPublicUrl - Whether URL is absolute
   * @param {String} module - Microservice module name
   * @returns {Promise} - Resolves with response data
   */
  request(url, options, isPublicUrl, module) {
    return this.requestQueue.add(() => {
      return super.request(url, options, isPublicUrl, module);
    });
  }
}
