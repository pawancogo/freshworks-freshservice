export const difference = (setA, setB) => {
	const differenceSet = new Set();
	for (const elem of setA) {
		if (!setB.has(elem)) {
			differenceSet.add(elem);
		}
	}
	return differenceSet;
}

export const every = (setA, callback) => {
	if (!setA?.size) return true
	for (const value of setA) {
		if (!callback(value)) {
			return false;
		}
	}
	return true;
}

export const filter = (setA, callback) => {
	const result = new Set();
	if (!setA) return result;
	for (const value of setA) {
		if (callback(value)) {
			result.add(value);
		}
	}
	return result;
}

export const intersection = (setA, setB) => {
	const intersectionSet = new Set();
	if (!setA) return intersectionSet;
	for (const elem of setB) { // Iterate over the smaller set for efficiency
		if (setA.has(elem)) {
			intersectionSet.add(elem);
		}
	}
	return intersectionSet;
}
