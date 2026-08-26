import config from 'freshservice/config/environment';

const setupD3 = async (hooks) => {

	const importD3 = async () => {
		const d3Imports = [
			import('d3-zoom'),
			import('d3-drag'),
			import('d3-selection'),
			import('d3-hierarchy'),
			import('d3-shape')
		];

		return Promise.all(d3Imports);
	}

	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await importD3();
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await importD3();
		});
	}
};

export { setupD3 };
