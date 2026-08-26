import { settled } from '@ember/test-helpers';

/**
 * Safe helper to visit urls that possibly can have 'transition.abort()'
 *
 * @param {*} visit: Method that calls `visitable` of 'ember-cli-page-object'
 * @example: 
 * 	Usage: await safeVisit(() => alertList.visit()); 
 */
async function safeVisit(visit) {
	try {
		await visit();
	} catch (e) {
		if (e.message !== 'TransitionAborted') {
				throw e;
		}
	}
	await settled();
}

export default safeVisit;