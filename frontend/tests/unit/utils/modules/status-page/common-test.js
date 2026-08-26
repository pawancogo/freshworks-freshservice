import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { showErrorMessages, getCurrentStatusPage } from 'freshservice/utils/modules/status-page/common';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Utility | modules/status-page/common', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	hooks.beforeEach(function () {
		this.intl = this.owner.lookup('service:intl');
		this.flashMessages = this.owner.lookup('service:flash-messages');
		this.store = this.owner.lookup('service:store');
	});
	test('it translates known error codes', function (assert) {
		let flashStub = sinon.stub(this.flashMessages, 'danger');
		showErrorMessages.call(
			{ intl: this.intl, flashMessages: this.flashMessages },
			{ errors: [{ detail: { field: 'email', code: 'invalid' } }] }
		);

		assert.ok(flashStub.called);
		let messages = flashStub.firstCall.args[1].messages;
		assert.strictEqual(
			messages[0].text,
			this.intl.t('fs.errors.invalid_field', { field: 'email' })
		);
	});

	test('it translates duplicate name error', function (assert) {
		let flashStub = sinon.stub(this.flashMessages, 'danger');

		showErrorMessages.call(
			{ intl: this.intl, flashMessages: this.flashMessages },
			{
				errors: [{ detail: { field: 'name', code: 'duplicate name' } }],
			}
		);

		assert.ok(flashStub.called);
		let messages = flashStub.firstCall.args[1].messages;
		assert.strictEqual(
			messages[0].text,
			this.intl.t(`fs.status_page.errors.duplicate_status`)
		);
	});

	test('it falls back to default message if translation key is missing', function (assert) {
		sinon.stub(this.intl, 'exists').returns(false);
		let flashStub = sinon.stub(this.flashMessages, 'danger');

		showErrorMessages.call(
			{ intl: this.intl, flashMessages: this.flashMessages },
			{ errors: [{ detail: { field: 'username', code: 'unknown' } }] }
		);

		assert.ok(flashStub.called);
		let messages = flashStub.firstCall.args[1].messages;
		assert.strictEqual(
			messages[0].text,
			this.intl.t('fs.errors.something_went_wrong')
		);
	});

	test('getCurrentStatusPage returns the status-page record when status_page_id is found in route params', function (assert) {
		const statusPageRecord = this.store.push({
			data: { id: '42', type: 'status-page', attributes: { name: 'Test Page' } }
		});

		const mockRouter = {
			currentRoute: { params: { status_page_id: '42' } }
		};

		const result = getCurrentStatusPage(this.store, mockRouter);

		assert.strictEqual(result, statusPageRecord, 'Returns the status-page record from the store for the given route status_page_id');
	});
});
