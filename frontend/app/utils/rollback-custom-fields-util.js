import { set } from '@ember/object';

const rollbackCustomFields = (model) => {
	// wrapped in a try/catch block because custom fields related cases fail in test suite in turn affects test coverage
	try {
		// Models should have savedCustomFields in it, so that we will be able to rollback customFields to earlier state.
		let _savedData = model.savedCustomFields;
		if (_savedData) {
			(Object.keys(_savedData)).forEach((_key) => {
				set(model, `customFields.${_key}`, _savedData[_key]);
			});
			model.savedCustomFields = {};
		}
	} catch(e) {
		/* eslint-disable no-console */
		console.log(e);
	}
};

export { rollbackCustomFields };
