import { inject as service } from '@ember/service';
import Service from '@ember/service';
import { task, all } from 'ember-concurrency';

/**
 * @extends Service
 * @description
 * - All modules freddy suggestions count and list apis are handled here.
 */
export default class SimilarSuggestionsService extends Service {
	@service store;
	@service intl;
  @service flashMessages;

  /**
   * @param modules - List of modules can be passed here
   * @param freddyConfig - freddy configurations which are needed like api path, payload path should be passed here
   * @param model - TCPR model which is currently handled should be passed here
   * @description
   * - This method will give the list of ids from the passed module (TCPR) which are suggested by freddy.
   */
  @(task(function* (modules = [], freddyConfig = {}, model) {
    let similarSuggestions = {};
    const promises = modules.reduce((promiseArr, module) => {
      const promise = model[freddyConfig[module].fetchId]()?.then((response) => {
        similarSuggestions[module]= response;
        return response;
      }).catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      });
      promiseArr.push(promise);
      return promiseArr;
    }, []);

    const response = yield all(promises);
    let similarSuggestionsResponse = {};

    if(response.length) {
      similarSuggestionsResponse = modules.reduce((object, module) => {
        if(similarSuggestions[module]) {
          object[module] = similarSuggestions[module][freddyConfig[module].fetchIdPayload];
        }
        return object;
      }, similarSuggestionsResponse)
    }

    return similarSuggestionsResponse;
	}).drop()) getSimilarSuggestions;

	/**
	 * Task to fetch suggestions list based on the provided module and configuration.
	 *
	 * This task uses the provided `module`, `freddyConfig`, `model`, and `payload` to fetch
	 * the suggestions list. It calls the fetch method specified in the `freddyConfig` for the
	 * given module and passes the `payload` to it and return response.
	 *
	 * @param {string} module - The module for which suggestions are being fetched.
	 * @param {Object} freddyConfig - Configuration object containing config for different modules.
	 * @param {Object} model - The model instance on which the fetch method will be called.
	 * @param {Object} [payload={}] - Mandatory payload to be passed to the fetch method.
	 * @returns {Promise<Object>} - Response
	 */
	@(task(function* (module, freddyConfig = {}, model, payload = {}) {
      try {
        const response = yield model[freddyConfig[module].fetchContent](payload);
        return response;
      } catch {
        this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
      }
	}).drop())
	getSuggestionsList;
}
