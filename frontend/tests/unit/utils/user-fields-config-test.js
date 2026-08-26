import { module, test } from 'qunit';
import sinon from 'sinon';
import { getUserFieldsConfig } from 'freshservice/utils/user-fields-config';

module('Unit | Utility | user-fields-config', function () {
	function buildIntlStub() {
		return {
			t: sinon.stub().callsFake((key) => key),
		};
	}

	function minimalUser(overrides = {}) {
		return {
			secondaryEmails: null,
			departments: [{ id: 1, name: 'Dept One' }],
			departmentHead: true,
			changeDepartmentHead: true,
			language: null,
			...overrides,
		};
	}

	function findField(config, key) {
		return config.find((f) => f.key === key);
	}

	test('when isMSPEnabled is true, department-related labels use MSP translation keys', function (assert) {
		const intl = buildIntlStub();
		const user = minimalUser();
		const config = getUserFieldsConfig({
			user,
			reportingManager: null,
			intl,
			isMSPEnabled: true,
		});

		assert.strictEqual(
			findField(config, 'departments').label,
			'fs.common.department_msp',
			'departments label uses MSP key'
		);
		assert.strictEqual(
			findField(config, 'can_see_all_tickets_from_this_department').label,
			'fs.clients.contact.can_see_all_tickets_from_this_department_msp',
			'tickets visibility label uses MSP key'
		);
		assert.strictEqual(
			findField(config, 'can_see_all_changes_from_this_department').label,
			'fs.tickets.requester_view.can_see_all_changes_from_this_department_msp',
			'changes visibility label uses MSP key'
		);
	});

	test('when isMSPEnabled is false, department-related labels use non-MSP translation keys', function (assert) {
		const intl = buildIntlStub();
		const user = minimalUser();
		const config = getUserFieldsConfig({
			user,
			reportingManager: null,
			intl,
			isMSPEnabled: false,
		});

		assert.strictEqual(findField(config, 'departments').label, 'fs.common.department');
		assert.strictEqual(
			findField(config, 'can_see_all_tickets_from_this_department').label,
			'fs.clients.contact.can_see_all_tickets_from_this_department'
		);
		assert.strictEqual(
			findField(config, 'can_see_all_changes_from_this_department').label,
			'fs.tickets.requester_view.can_see_all_changes_from_this_department'
		);
	});
});
