import { isPresent } from '@ember/utils';
import { jsonStringify } from "freshservice/utils/common";
import window from 'ember-window-mock';

const getModuleDataFromLS = (moduleName, key = '', defaultValue = {}) => {
	let moduleData = window.localStorage.getItem(moduleName);

	if (isPresent(moduleData)) {
		try {
			moduleData = JSON.parse(moduleData);
		} catch {
			moduleData = {};
		}
	}

	if (key) {
		return moduleData && moduleData[key] ? moduleData[key] : defaultValue;
	}

	return moduleData;
}

const setModuleDataInLS = (moduleName, key, value) => {
	let moduleData = getModuleDataFromLS(moduleName) || {};

	if (key) {
		moduleData[key] = value;
	} else {
		moduleData = value
	}

	window.localStorage.setItem(moduleName, jsonStringify(moduleData));
}

const removeModuleDataInLS = (moduleName, key) => {
	let moduleData = getModuleDataFromLS(moduleName) || {};

	if (moduleData[key]) {
		window.localStorage.removeItem(moduleName[key]);
	}
}

export {
	getModuleDataFromLS,
	setModuleDataInLS,
	removeModuleDataInLS
};