import config from 'freshservice/config/environment';

const setupFullCalendar = async (hooks) => {
	const importFullCalendar = async () => {
		await import('@fullcalendar/core');

		let calendarImports = [
			import('@fullcalendar/daygrid'),
			import('@fullcalendar/timegrid'),
			import('@fullcalendar/common')
		];

		return Promise.all(calendarImports);
	};

	const invokedFromQunitBegin = !hooks;
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (invokedFromQunitBegin) {
		await importFullCalendar();
	} else if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			await importFullCalendar();
		});
	}
};

export { setupFullCalendar };
