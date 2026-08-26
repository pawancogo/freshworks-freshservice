import config from 'freshservice/config/environment';
import importCryptoJs from 'freshservice/utils/dynamic-auto-imports/crypto-js';

const setupCryptoJs = async (hooks) => {
	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await importCryptoJs();
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await importCryptoJs();
		});
	}
};

export { setupCryptoJs };
