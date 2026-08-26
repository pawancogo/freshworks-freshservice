
const interpolation = (string, obj) => {
	const names = Object.keys(obj);
	const values = names.map(key => obj[key]);
	return new Function(...names, `return \`${string}\`;`)(...values);
}

export {
	interpolation
}
