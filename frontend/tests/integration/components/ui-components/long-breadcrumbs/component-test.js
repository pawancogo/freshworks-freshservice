import { module, test } from 'qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import LongBreadCrumbPO from 'freshservice/tests/pages/components/ui-components/long-breadcrumbs';
import sinon from 'sinon';
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupWindowMock } from 'ember-window-mock';

const ESM_TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
};

const BREADCRUMBS_DATA = [
	{ title: 'Home' },
	{ title: 'Category' },
	{ title: 'Subcategory' },
	{ title: 'Current Page' },
];

module('Integration | Component | long-breadcrumbs', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	async function renderComponent(thisInstance, breadcrumbs = BREADCRUMBS_DATA) {
		thisInstance.set('breadcrumbs', breadcrumbs);
		await render(
			hbs`<UiComponents::LongBreadcrumbs
					@breadcrumbs={{this.breadcrumbs}} @forceShow={{true}} />`
		);
	}

	// 1. Should render only the last two breadcrumbs and a dropdown button
	test('it should render only the last two breadcrumbs and a dropdown button', async function (assert) {
		assert.expect(4);
		await renderComponent(this);

		assert.equal(
			LongBreadCrumbPO.BreadCrumbs.length,
			3,
			'Should have only 3 breadcrumbs'
		);
		assert.equal(
			LongBreadCrumbPO.BreadCrumbs[0].text,
			BREADCRUMBS_DATA[0].title,
			'The first breadcrumb name should match'
		);
		assert.equal(
			LongBreadCrumbPO.BreadCrumbs[1].text,
			BREADCRUMBS_DATA[BREADCRUMBS_DATA.length - 2].title,
			'The second breadcrumb in the view should be the second to last breadcrumb in the array'
		);
		assert.equal(
			LongBreadCrumbPO.BreadCrumbs[2].text,
			BREADCRUMBS_DATA[BREADCRUMBS_DATA.length - 1].title,
			'The third breadcrumb in the view should be the last breadcrumb in the array'
		);
	});

	// 2. Should display breadcrumbs directly when the no of breadcrumbs length is 3 or less
	test('it should display breadcrumbs directly when the no of breadcrumbs length is 3 or less', async function (assert) {
		assert.expect(6);
		let breadcrumbs = [{ title: 'Home' }];
		await renderComponent(this, breadcrumbs);

		assert.equal(
			LongBreadCrumbPO.BreadCrumbs.length,
			1,
			'Should render only one breadcrumb'
		);
		assert.notOk(
			LongBreadCrumbPO.isDropdownVisible,
			'Should not render the dropdown button'
		);

		breadcrumbs.push({ title: 'Category' });
		await renderComponent(this, breadcrumbs);

		assert.equal(
			LongBreadCrumbPO.BreadCrumbs.length,
			2,
			'Should render only two breadcrumb'
		);
		assert.notOk(
			LongBreadCrumbPO.isDropdownVisible,
			'Should not render the dropdown button'
		);

		breadcrumbs.push({ title: 'Sub Categoy' });
		await renderComponent(this, breadcrumbs);

		assert.equal(
			LongBreadCrumbPO.BreadCrumbs.length,
			3,
			'Should render only two breadcrumb'
		);
		assert.notOk(
			LongBreadCrumbPO.isDropdownVisible,
			'Should not render the dropdown button'
		);
	});

	// 3. Should display ... when there are more than 3 breadcrumbs
	test('it should display ... when there are more than 3 breadcrumbs', async function (assert) {
		assert.expect(1);
		await renderComponent(this);
		assert.ok(
			LongBreadCrumbPO.isDropdownVisible,
			'Should render the dropdown button'
		);
	});

	// 4. Should display the dropdown menu when the dropdown button is clicked
	test('it should display the dropdown menu when the dropdown button is clicked', async function (assert) {
		assert.expect(2);
		await renderComponent(this);

		await LongBreadCrumbPO.openDropdown();
		assert.ok(
			LongBreadCrumbPO.isDropdownContentVisible,
			'Should display the dropdown menu'
		);
		assert.ok(
			LongBreadCrumbPO.dropdownContentText.includes(BREADCRUMBS_DATA[1].title),
			'Should display the dropdown menu'
		);
	});

	// 5. Should call the breadcrumb.onClick when a breadcrumb is clicked
	test('it should call the breadcrumb.onClick callback when a breadcrumb is clicked', async function (assert) {
		assert.expect(2);
		const breadcrumbs = [
			{
				title: 'Home',
				onClick: sinon.spy(),
			},
			{
				title: 'Category',
				onClick: sinon.spy(),
			},
			{
				title: 'Sub Category',
			},
			{
				title: 'Folder',
				onClick: sinon.spy(),
			},
		];
		await renderComponent(this, breadcrumbs);

		await LongBreadCrumbPO.clickBreadCrumb();
		await LongBreadCrumbPO.openDropdown();
		await LongBreadCrumbPO.clickDDBreadCrumb();

		assert.ok(
			breadcrumbs[0].onClick.calledOnce,
			'on click callback called once'
		);
		assert.ok(
			breadcrumbs[1].onClick.calledOnce,
			'on click inside dropdown callback called once'
		);
	});

	// 6. Should render workspace breadcrumb in admin page
	test('should render workspace breadcrumb in admin page', async function (assert) {
		assert.expect(3);
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: false,
		});
		this.set('breadcrumbs', BREADCRUMBS_DATA);
		await render(
			hbs`<UiComponents::LongBreadcrumbs
					@breadcrumbs={{this.breadcrumbs}} @isAdminPage={{true}} @forceShow={{true}}/>`
		);
		assert.ok(breadCrumb.globalWorkspace);
		await click('.long-breadcrumbs-dropdown');
		await LongBreadCrumbPO.openDropdown();
		assert.ok(
			LongBreadCrumbPO.isDropdownContentVisible,
			'Should display the dropdown menu'
		);
		assert.ok(
			LongBreadCrumbPO.dropdownContentText.includes(BREADCRUMBS_DATA[1].title),
			'Should display the dropdown menu'
		);
	});
});
