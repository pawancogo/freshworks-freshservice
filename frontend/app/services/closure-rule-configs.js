import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';

/**
 * Service: class ClosureRuleConfigsService
 * A common service that acts as a single layer to fetch and retrieve all configured closure rules
 */
export default class ClosureRuleConfigsService extends Service {
	@service fetch;

	closureRuleConfigs = {};

	/**
	 * @public
	 *
	 * checks if passed rule is enabled in ticket closure rules.
	 * @param module {String}
	 * @param type {String}
	 * @param rule {Array of Strings}
	 */
	@action
	isClosureRuleEnabled(module, type, status, options) {
		let rulesConfigured = this.closureRuleConfigs?.[module]?.[type]?.[status] || [];
		return options?.filter(rule => rulesConfigured.includes(rule)).length > 0;
	}

	/**
	 * @public
	 *
	 * Should not be invoked from outside.
	 * Fetches all configured closure rules
	 */
	@(task(function* () {
		let response = yield this.fetch.request('closure-rules', { method: 'GET' }).catch(() => {
			/* eslint-disable no-console */
			console.error("Closure rule config fetch API failed");
		});
		response && (this.closureRuleConfigs = response.closure_rules);
	}).restartable()) fetchConfigs;
}
