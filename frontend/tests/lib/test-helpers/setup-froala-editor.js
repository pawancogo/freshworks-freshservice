import config from 'freshservice/config/environment';

/**
 * Setup Froala Editor for your unit and integration tests.
 *
 * @param {Object} hooks
 */
 const setupFroalaEditor = async (hooks) => {
	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await import('froala-editor');
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await import('froala-editor');
		});
	}
};

export { setupFroalaEditor };
