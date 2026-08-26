function filterKeysFromFixture(fixtureObject, keysToFilter) {
	const filteredJSON = Object.fromEntries(
		Object.entries(fixtureObject).filter(([key]) => keysToFilter.includes(key))
	);
	
	return filteredJSON;
}

export {
	filterKeysFromFixture
}
