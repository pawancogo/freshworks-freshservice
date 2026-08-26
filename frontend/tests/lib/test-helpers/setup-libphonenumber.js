import config from 'freshservice/config/environment';

/**
 * Setup libphonenumber for your unit and integration tests.
 *
 * @param {Object} hooks
 */
const setupLibPhoneNumber = async (hooks) => {
	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await import('libphonenumber-js');
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await import('libphonenumber-js');
		});
	}
};

export { setupLibPhoneNumber };
