import { module, test } from 'qunit';
import { Slice } from 'freshservice/helpers/slice';

module('Unit | Helper | slice', function() {
	test('returns sliced array', function(assert) {
		assert.deepEqual(Slice([[1, 2, 3, 4], [0, 1]]), [1, 2, 3, 4].slice(0, 1));
	});

	test('it throws an error when array is not passed', function(assert) {
		assert.throws(function() {
					Slice([{}, [0, 1]]);
				},
				/Array not passed/,
				'throws an error',
		);
	});
});
