import { helper } from '@ember/component/helper';
// Deprecable after version 3.23 of ember.
export function Slice(params = []) {
	const [arr = [], [start = 0, end = 0]] = params;
	if(!Array.isArray(arr))
		throw new Error('Array not passed', arr);

	return arr.slice(start, end);
}

export default helper(Slice);

