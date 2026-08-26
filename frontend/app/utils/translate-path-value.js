export default function translatePaths(obj, intlService) {
	if (!obj.translated) {
		const isValuePathPattern = /^fs\.\S*$/;
		let keys = Array.isArray(obj) ? obj : Object.keys(obj);

		keys.forEach(key => {
			let isObject = (typeof obj[key] === 'object') || (typeof key === 'object');
			let isArray = Array.isArray(obj[key] || key);

			if (isObject || isArray) {
				translatePaths(obj[key] || key, intlService);
			} else if (isValuePathPattern.test(obj[key])) {
				obj[key] = intlService.t(obj[key]);
				obj.translated = true;
			}
		});
	}
	return obj;
}
