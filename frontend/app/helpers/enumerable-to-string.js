import Helper from '@ember/component/helper';

/**
 * Enumerable to string helper
 *
 * Returns concatenated string, if plain array
 * Returns concatenated string of values based on given attribute, if array of objects
 * Returns empty string, otherwise
 *
 * Usage:
 * 1. params = ['foo', 'bar']
 *    {{enumerable-to-string params}}           ---> 'foo, bar'
 *
 * 2. params = [{id: 1, name: 'foo', }, {id: 2, name: 'bar'}]
 *    {{enumerable-to-string params 'name'}}    ---> 'foo, bar'
 */
export default class EnumerableToString extends Helper {
	compute([list, value]) {
		return Array.isArray(list)
			? list.map(param => param[value] || param).join(', ')
			: "";
	}
}
