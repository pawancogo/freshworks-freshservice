import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { 
	isLocationsLookupField,
	modifyIncomingValueForChangeLocationsLookupField,
	modifyOutgoingValueForChangeLocationsLookupField
} from 'freshservice/utils/locations-lookup-utils';

module('Unit | Utility | locations-lookup-utils', function (hooks) {
	setupTest(hooks);

	const arrayOfObjects = [{ id: '51'}, { id: '52'}];
	const arrayOfStrings = ['51', '52'];

	test('isLocationsLookupField util function', function (assert) {
		const query = {
			value: [{ id: '51'}, { id: '52'}],
			condition: 'cf_lf_cf_lookup_location',
			type: 'custom_field',
			operator: 'is_in',
			datasource: 1
		}
		assert.true(isLocationsLookupField(query), 'returns true if query filter is custom lookup locations field');
		
		assert.false(isLocationsLookupField({...query, datasource: 2 }), 'returns false if query filter datasource is not custom lookup locations field');
	});

	test('modifyIncomingValueForChangeLocationsLookupField util function', function (assert) {
		assert.deepEqual(
			modifyIncomingValueForChangeLocationsLookupField(arrayOfObjects),
			arrayOfStrings,
			'returns incoming values successfully with modification'
		);
		assert.deepEqual(
			modifyIncomingValueForChangeLocationsLookupField(arrayOfStrings),
			arrayOfStrings,
			'returns incoming values successfully without modification'
		);
	});

	test('modifyOutgoingValueForChangeLocationsLookupField util function', function (assert) {
		assert.deepEqual(
			modifyOutgoingValueForChangeLocationsLookupField(arrayOfStrings),
			arrayOfObjects,
			'returns outgoing values successfully with modification'
		);
		assert.deepEqual(
			modifyOutgoingValueForChangeLocationsLookupField(arrayOfObjects),
			arrayOfObjects,
			'returns outgoing values successfully without modification'
		);
	});
});
