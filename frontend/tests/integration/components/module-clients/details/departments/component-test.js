import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import Service from '@ember/service';
import { click, render, find, fillIn, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { triggerKeyDown } from 'ember-keyboard';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { TABLE_CONFIG } from 'freshservice/constants/clients/departments-table-config';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Departments from 'freshservice/tests/pages/components/module-clients/departments';
import TimeUtil from 'freshservice/utils/time-util';
import Department_Detail from 'freshservice/mirage/fixtures/departments_detail';

import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_ACCOUNT = {
	accountData: {
		mode: 'msp'
	},
	features: []
};

const TEST_USER = {
	isAdmin: true,
	preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
	privileges: [
		'manage_department',
		'delete_department'
	]
};

class RouterStub extends Service {
	currentRoute = {
		params: {
			client_id: 2
		},
		queryParams: {
			order_by: 'name',
			order_type: 'desc',
			per_page: 5,
			page: 1
		}
	};
	transitionTo(queryParams) {
		this.queryParams = queryParams;
	}
}

module('Integration | Component | module-clients | details | departments', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	async function renderComponent() {
		await render(hbs`
			<div>
				<div id="rigth-quick-actions"></div>
				<ModuleClients::Details::Departments
					@clickImport={{this.clickImport}}
					@openExportModal={{this.openExportModal}}
				/>
		</div>`
		);
	}

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.dateTimeFormatsService = this.owner.lookup('service:date-time-formats');
		this.moment = this.owner.lookup('service:moment');
		this.currentAccount.msp = true;
		stubCurrentUser(TEST_USER);
    // Register the stubbed service
		this.owner.unregister('service:router');
    this.owner.register('service:router', RouterStub);
    this.set('router', this.owner.lookup('service:router'));
		this.server.loadFixtures('department_fields');
		this.set('clickImport', sinon.spy());
		this.set('openExportModal', sinon.spy());
	});

	test('MSP_ENV: it renders', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('departments');
		await renderComponent();

		assert.dom('.client-details-container').exists('')
			.hasTagName('div');
	});

	test('MSP_ENV: should paginate to next page', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('departments');
		await renderComponent();

		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.get('/api/_/departments', (schema, request) => {
			assert.equal(request.queryParams.page, 2, `next page: ${request.queryParams.page} has been called`);
			return DEPARTMENTS_MOCK_DATA;
		});
		await click('.client-details-container #top-pagination-next');
	});

	test('MSP_ENV: should paginate to first page if invalid page number provided', async function (assert) {
		assert.expect(3);
		this.server.loadFixtures('requesters');
		// Register the stubbed service
		this.owner.unregister('service:router');
		class RouterStubNew extends RouterStub {
			constructor() {
				super();
				this.currentRoute.queryParams.page = 100;
			}
		}
		this.owner.register('service:router', RouterStubNew);
		this.set('router', this.owner.lookup('service:router'));
		let firstPageCalled = false;
		this.server.get('/api/_/departments', (schema, request) => {
		if (request.queryParams.page === '1') {
			firstPageCalled = true;
		}
		assert.ok(`page number: ${request.queryParams.page} has been called`);
		return { departments: this.server.db.departments, meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});
		await renderComponent();
		assert.true(firstPageCalled, 'first page api called when invalid page number provided');
	});

	test('MSP_ENV: should open add department modal', async function (assert) {
		assert.expect(3);
		this.server.loadFixtures('departments');
		// Act
		await renderComponent();
		this.server.post('/api/_/departments', () => {
			assert.ok('save clicked');
			return { department: { id: 1234, name: 'New department' } };
		});
		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.post('/api/_/departments', DEPARTMENTS_MOCK_DATA);

		await click('[data-test-id="add-department-btn"]');
		assert.dom('.client-department-add-modal').exists();

		//close modal without save
		await click('[data-test-id="add-department-btn"]');
		assert.dom('.client-department-add-modal').exists();
		await fillIn('[data-test-field-name="name"] input', 'test');
		await click('.client-department-add-modal .ember-modal-close');
		assert.dom('.client-department-add-modal').doesNotExist();
	});

	test('MSP_ENV: should test Keyboard shortcuts on table for next page', async function (assert) {
		assert.expect(4);
		TABLE_CONFIG.PER_PAGE = 5;
		this.server.loadFixtures('departments');
		await renderComponent();
		assert.dom('table tbody tr:nth-of-type(1)').hasClass('highlight-marker', 'first row in table is by default highlighted');
		await triggerKeyDown('ArrowDown');
		assert.dom('table tbody tr:nth-of-type(1)').hasNoClass('highlight-marker', 'first highlight removed after arrowdown');
		assert.dom('table tbody tr:nth-of-type(2)').hasClass('highlight-marker', 'second row is highlighted on arraowdown press');
		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.get('/api/_/departments', (schema, request) => {
			assert.equal(request.queryParams.page, 2, `next page rendered`);
			return DEPARTMENTS_MOCK_DATA;
		});
		await triggerKeyDown('Enter');
		await triggerKeyDown('Alt+ArrowRight');
	});

	test('MSP_ENV: should test Keyboard shortcuts on table for prev page', async function (assert) {
		assert.expect(4);
		TABLE_CONFIG.PER_PAGE = 5;
		this.server.loadFixtures('departments');

		class RouterStubNew extends RouterStub {
			constructor() {
				super();
				this.currentRoute.queryParams.page = 2;
			}
		}
		// Register the stubbed service
		this.owner.unregister('service:router');
    this.owner.register('service:router', RouterStubNew);
    this.set('router', this.owner.lookup('service:router'));

		await renderComponent();
		assert.dom('table tbody tr:nth-of-type(1)').hasClass('highlight-marker', 'first row in table is by default highlighted');
		await triggerKeyDown('ArrowDown');
		assert.dom('table tbody tr:nth-of-type(1)').hasNoClass('highlight-marker', 'first highlight removed after arrowdown');
		assert.dom('table tbody tr:nth-of-type(2)').hasClass('highlight-marker', 'second row is highlighted on arraowdown press');
		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.get('/api/_/departments', (schema, request) => {
			assert.equal(request.queryParams.page, 1, `previous page rendered`);
			return DEPARTMENTS_MOCK_DATA;
		});
		await triggerKeyDown('Alt+ArrowLeft');
	});

	test('MSP_ENV: should display department details', async function (assert) {
		assert.expect(2);
		const successFlash = spyFlashMessage('success');
		this.server.loadFixtures('departments');
		const spy = sinon.spy();
		this.set('updateSelectedItem', spy);
		this.set('selectedItem', 9085);

		// Act
		await render(hbs`
			<ModuleClients::Details::Departments 
			@selectedItem={{this.selectedItem}}
			@updateSelectedItem={{this.updateSelectedItem}}
		/>`
		);
		await triggerKeyDown('Enter');
		assert.dom('.department-details-container').exists();
		await click('.more-options-trigger');
		await click('[data-test-id="delete-department"]');
		await click('[data-test-id="modal-submit"]');
		assert.ok(successFlash.calledOnce);
	});

	test('MSP_ENV: should update model', async function (assert) {
		assert.expect(5);
		const successFlash = spyFlashMessage('success');
		const errorFlash = spyFlashMessage('danger');
		this.server.loadFixtures('departments');
		await renderComponent();

		//error
		const ERROR_RES = {
			'description': 'Update failed',
			'errors': [{
				'field': 'name',
				'message': '{\'error\':\'The location name already exists\'}',
				'code': 'duplicate_value'
			}]
		};
		this.server.post('/api/_/departments', () => (ERROR_RES), 400);
		await click('[data-test-id="add-department-btn"]');
		assert.dom('.client-department-add-modal').exists();
		await fillIn('[data-test-field-name="name"] input', 'test');
		await FormUtils.selectSingle('customFields.custom_dropdown', 1);
		await click('[data-test-id="modal-submit"]');
		assert.ok(errorFlash.calledOnce);

		//success
		this.server.post('/api/_/departments', () => {
			assert.ok('save clicked');
			return { department: { id: 1234, name: 'New department' } };
		});
		await click('[data-test-id="add-department-btn"]');
		assert.dom('.client-department-add-modal').exists();
		await fillIn('[data-test-field-name="name"] input', 'test');
		await click('[data-test-id="modal-submit"]');
		assert.ok(successFlash.calledOnce);
	});

	test('MSP_ENV: should search for departments', async function (assert) {
		assert.expect(5);
		this.server.loadFixtures('departments');
		await renderComponent();
		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.get('/api/_/departments/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'HR', `search queryparam q passed with value ${request.queryParams.q}`);
			return DEPARTMENTS_MOCK_DATA;
		});
		let searchBox = '.department-search-section input';
		await fillIn(searchBox, 'HR');
		await triggerEvent(searchBox, 'keyup');
		this.server.get('/api/_/departments', (schema, request) => {
			assert.false('q' in request.queryParams, `queryParam q is not passed on clearing search`);
			return DEPARTMENTS_MOCK_DATA;
		});
		await click('.department-search-section .search-clear');
		assert.equal(find(searchBox).value, '', 'search text cleared');
		this.server.get('/api/_/departments/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'Operations', `search queryparam q passed with value ${request.queryParams.q}`);
			return { departments: [], meta: { total_items: 0 } };
		});
		await fillIn(searchBox, 'Operations');
		await triggerEvent(searchBox, 'keyup');
		await assert.dom('img[data-test-id="no-search-results"]').exists('no result displayed');
	});

	test('MSP_ENV: departments search manual clear', async function (assert) {
		assert.expect(3);
		this.server.loadFixtures('departments');
		await renderComponent();
		const DEPARTMENTS_MOCK_DATA = this.server.db.departments;
		this.server.get('/api/_/departments/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'HR', `search queryparam q passed with value ${request.queryParams.q}`);
			return DEPARTMENTS_MOCK_DATA;
		});
		let searchBox = '.department-search-section input';
		await fillIn(searchBox, 'HR');
		await triggerEvent(searchBox, 'keyup');
		this.server.get('/api/_/departments', (schema, request) => {
			assert.false('q' in request.queryParams, `queryParam q is not passed on clearing search`);
			return DEPARTMENTS_MOCK_DATA;
		});
		
		await fillIn(searchBox, 'H');
		await triggerEvent(searchBox, 'keyup');
		await fillIn(searchBox, '');
		await triggerEvent(searchBox, 'keyup');
		assert.equal(find(searchBox).value, '', 'search text cleared');
	});

	test('MSP_ENV: table sort should trigger api', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('departments');
		await renderComponent();

		this.server.get('/api/_/departments', () => {
			assert.ok(`table sort header triggers api again`);
			return this.server.db.departments;
		});
		await click('[data-name="name"]');
	});

	test('MSP_ENV: should call departments api when comming directly from details screen', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('departments');
		this.server.get('/api/_/departments', () => {
			assert.ok('departments list api call triggered');
			return this.server.db.departments;
		});

		await render(hbs`
			<div>
				<div id="rigth-quick-actions"></div>
				<ModuleClients::Details::Departments @selectedItem={{9085}}/>
		</div>`);
		assert.dom('.department-details-container').exists();
		await click('.header-action-left.btn-link');
	});

	test('MSP_ENV: should render additional information accordion when department has custom fields', async function (assert) {
		assert.expect(24);
		
		const date = TimeUtil.formatDate(Department_Detail.custom_fields.testdate, this.dateTimeFormatsService.getFormat['dateTimeWithoutSecsAt'], this.moment);
		const expectedFields = [
			{ name: 'testdate', value: date, label: 'testdate field is rendered' },
			{ name: 'testurl', value: 'https://www.abcv.com', label: 'testurl field is rendered' },
			{ name: 'testphone', value: '9845654454', label: 'testphone field is rendered' },
			{ name: 'testnumber', value: '123', label: 'testnumber field is rendered' },
			{ name: 'Account Manager', value: 'Julian Alfred Pankratz', label: 'account_manager field is rendered' },
			{ name: 'Payroll Head', value: 'Vimme Vivaldi', label: 'payroll_head field is rendered' },
			{ name: 'Account Manager 2', value: 'Triss Merigold', label: 'account_manager_2 field is rendered' },
			{ name: 'Address', value: 'Kaer Morhen Keep Blue Mountains Kaedwen Northern Kingdoms', label: 'address field is rendered' },
			{ name: 'Account Manager 3', value: 'Zoltan Chivay', label: 'account_manager_3 field is rendered' },
			{ name: 'custom_dropdown', value: 'First Choice', label: 'test field is rendered' },
			{ name: 'testcheckbox', value: this.intl.t('fs.common.yes'), label: 'testcheckbox field is rendered' }
		];

		await render(hbs`
			<div>
				<ModuleClients::Details::Departments @selectedItem={{9093}}/>
		</div>`);

		assert.true(Departments.additionalInfo.isPresent, 'additional information accordion is rendered');
		assert.equal(Departments.additionalInfo.content.fields.length, expectedFields.length, 'expected number of custom fields are rendered');
		expectedFields.forEach((field, idx) => {
			assert.equal(Departments.additionalInfo.content.fields[idx].name, field.name, `${field.name} field name is rendered`);
			assert.equal(Departments.additionalInfo.content.fields[idx].value, field.value, `${field.name} field value is rendered`);
		  });
	})

	test('MSP_ENV: should not render additional information accordion when department has no custom fields', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('departments');
		await renderComponent();

		assert.false(Departments.additionalInfo.isPresent, 'additional information accordion is not rendered');
	});
});
