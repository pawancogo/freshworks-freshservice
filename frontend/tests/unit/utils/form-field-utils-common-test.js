import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getSupportedFileTypes } from 'freshservice/utils/form-field-utils/common';

module('Unit | Utility | form-field-utils/common', function (hooks) {
	setupTest(hooks);

	test('getSupportedFileTypes reads formserv_accepted_file_types and returns comma-separated dotted lowercase extensions', function (assert) {
		const field = {
			fieldOptions: {
				formserv_accepted_file_types: JSON.stringify(['PDF', ' .doc ', '.TXT'])
			}
		};
		assert.strictEqual(
			getSupportedFileTypes(field),
			'.pdf,.doc,.txt',
			'each entry is trimmed, lowercased, and prefixed with a dot when missing'
		);
	});

	test('getSupportedFileTypes uses allowed_file_types when formserv_accepted_file_types is absent', function (assert) {
		const field = {
			fieldOptions: {
				allowed_file_types: JSON.stringify(['png', '.GIF'])
			}
		};
		assert.strictEqual(
			getSupportedFileTypes(field),
			'.png,.gif',
			'legacy allowed_file_types string is parsed the same way as formserv'
		);
	});

	test('getSupportedFileTypes prefers formserv_accepted_file_types over allowed_file_types when both are set', function (assert) {
		const field = {
			fieldOptions: {
				formserv_accepted_file_types: JSON.stringify(['pdf']),
				allowed_file_types: JSON.stringify(['exe', 'bat'])
			}
		};
		assert.strictEqual(
			getSupportedFileTypes(field),
			'.pdf',
			'only formserv list is used so accept= matches configured attachment policy'
		);
	});

	test('getSupportedFileTypes appends .jpg when the list includes .jpeg but not .jpg', function (assert) {
		const field = {
			fieldOptions: {
				formserv_accepted_file_types: JSON.stringify(['jpeg', 'pdf'])
			}
		};
		assert.strictEqual(
			getSupportedFileTypes(field),
			'.jpeg,.pdf,.jpg',
			'file inputs often treat .jpg and .jpeg interchangeably; both are accepted'
		);
	});

	test('getSupportedFileTypes does not duplicate .jpg when it is already listed alongside .jpeg', function (assert) {
		const field = {
			fieldOptions: {
				formserv_accepted_file_types: JSON.stringify(['.jpeg', '.jpg'])
			}
		};
		assert.strictEqual(getSupportedFileTypes(field), '.jpeg,.jpg');
	});

	test('getSupportedFileTypes does not add .jpeg when only .jpg appears in the configured list', function (assert) {
		const field = {
			fieldOptions: {
				formserv_accepted_file_types: JSON.stringify(['jpg', 'png'])
			}
		};
		assert.strictEqual(getSupportedFileTypes(field), '.jpg,.png');
	});
});
