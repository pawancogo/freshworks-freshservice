/** An in-memory implementation of the browser cache that can be used to test caching strategies in a node environment. */
class SwCacheMock {
  cache;

  constructor() {
    this.cache = new Map();
  }

  /**
   * Returns a an array of Cache keys.
   */
  async keys() {
    let keys = Array.from(this.cache.keys());

    return keys;
  }

  /**
   * Takes both a request and its response and adds it to the given cache.
   * @param request The request key to add to the cache
   * @param response The response value to add to the cache key
   */
	async put(request, response) {
    let relevantRequest = request;

    for (const [key] of this.cache.entries()) {
      if (key.url === request.url) {
        relevantRequest = key;
        break;
      }
    }
    this.cache = this.cache.set(relevantRequest, response);
  }

  /**
   * Deletes all the Caches
   */
  deleteAll() {
    this.cache = new Map();
  }

  /**
   * Deletes the specifc URL's cached data
   */
  async delete(url) {
    this.cache.forEach((value, key) => { 
      if (key.url == url) {
        this.cache.delete(key);
      }
    });
  }
}

export default SwCacheMock;