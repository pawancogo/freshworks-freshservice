import config from 'freshservice/config/environment';

const setupTributejs = async (hooks) => {
	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await import('tributejs');
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await import('tributejs');
		});
	}
};

export {
	setupTributejs
};
