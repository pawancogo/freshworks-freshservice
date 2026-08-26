import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, click, waitUntil} from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { drag } from 'ember-sortable/test-support/helpers';
import { create } from 'ember-cli-page-object';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import CUSTOM_STATUS_PAGE from 'freshservice/tests/pages/components/admin/status-page/customization/custom-status';
import PREVIEW from 'freshservice/tests/pages/components/admin/status-page/preview';
import StatusPageUtils from 'freshservice/utils/status-page';
const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 8,
};
const CustomStatusPage = create(CUSTOM_STATUS_PAGE);
module(
	'Integration | Component | admin/status-page/customization/custom-status',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			const router = this.owner.lookup('service:router');
			this.intl = this.owner.lookup('service:intl');
			const sinon = getSinonContext();
			this.statusPageService = this.owner.lookup('service:status-page');
			stubCurrentAccount(STUB_ACCOUNT);
			this.server.loadFixtures('status-page/disruption-statuses');
			this.server.loadFixtures('status-page/limits');
			await this.store.findAll('workspace');
			
			const statusPages = await this.store.findAll('status-page');
			const statusPage = await this.store.findRecord('status-page', statusPages.firstObject.id)

			sinon.stub(router, 'transitionTo').callsFake((routeName) => {
				const fakeTransition = {
					from: { name: 'admin.status-pages.show.customization.custom-status' },
					to: { name: routeName },
					abort: () => {}
				};
				router.trigger('routeWillChange', fakeTransition);
			});

			setProperties(this, {
				router,
				sinon,
				successFlash: spyFlashMessage('success'),
				statusPage: statusPage,
			});
			await Promise.all([
				this.statusPage.disruptionStatuses,
				this.statusPage.statusesLimits
			]);
			await renderComponent();
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('router:main');
		});
		const renderComponent = async () => {
			await render(hbs`
			<Admin::StatusPage::Customization
					@model={{this.statusPage}}
			/>
			<Admin::StatusPage::Customization::CustomStatus
					@model={{this.statusPage}}
			/>
			<div id="status-page-customization-footer"></div>
			`);
		};

		const ACCORDIONS = [
			{ type: 'Incident', index: 0 },
			{ type: 'Maintenance', index: 1 },
		];

		ACCORDIONS.forEach(({ type, index }) => {
			test(`${type} accordion renders the custom status form with correct fields, along with Save and Cancel buttons`, async function (assert) {
				const ACCORDION = CustomStatusPage.accordions.objectAt(index);
				await click('[data-test-id="custom-status-pane-tab"]');
				let isIncident = type === 'Incident';

				assert.ok(
					isIncident ? ACCORDION.isExpanded.isPresent : true,
					`${type} accordion should be expanded by default`
				);

				assert.notOk(
					!isIncident ? ACCORDION.isExpanded.isPresent : false,
					`${type} accordion should be collapsed by default`
				);

				await ACCORDION.header.click();
				assert.ok(
					!isIncident ? ACCORDION.isExpanded.isPresent : true,
					`${type} accordion expands after clicking`
				);

				assert.strictEqual(CustomStatusPage.accordions.length, 2, 'Two accordions should be rendered.');

				const accordionTitle =
					type === 'Incident'
						? this.intl.t(
								'fs.status_page.customization.custom_status.incidents.title'
						  )
						: this.intl.t(
								'fs.status_page.customization.custom_status.maintenance.title'
						  );

				assert.strictEqual(
					ACCORDION.header.title.text,
					accordionTitle,
					`${type} accordion has the correct header title`
				);

				assert.equal(
					ACCORDION.content.list.length,
					10,
					'Expected 10 list items'
				);
				assert
					.dom(CustomStatusPage.applyButton.scope)
					.isDisabled('Apply Changes button should be disabled initially');
				await ACCORDION.content.list.objectAt(4).deleteButton.click();
				assert.equal(
					ACCORDION.content.list.length,
					9,
					'Expected 9 list items after deletion'
				);
				assert
					.dom(CustomStatusPage.applyButton.scope)
					.isNotDisabled(
						'Apply Changes button should be enabled after modification'
					);
			});

			test('Deleting and adding multiple items updates the list correctly', async function (assert) {
				assert.expect(2);
				await click('[data-test-id="custom-status-pane-tab"]');
				const ACCORDION = CustomStatusPage.accordions.objectAt(index);

				await ACCORDION.content.list.objectAt(1).deleteButton.click();
				await ACCORDION.content.list.objectAt(2).deleteButton.click();

				assert.equal(
					ACCORDION.content.list.length,
					8,
					'Expected 8 list items after deletion'
				);
				await ACCORDION.content.addListItem.click();
				await ACCORDION.content.addListItem.click();
				await settled();
				assert
					.dom(ACCORDION.content.addListItem.scope)
					.hasAttribute(
						'disabled',
						'',
						'Add button should be hidden when max limit is reached'
					);
			});
			test('Reordering statuses updates the list correctly', async function (assert) {
				assert.expect(2);
				await click('[data-test-id="custom-status-pane-tab"]');
				const ACCORDION = CustomStatusPage.accordions[index];
				
				assert
					.dom(CustomStatusPage.applyButton.scope)
					.isDisabled('Apply Changes button should be disabled initially');

				await drag(
					'mouse',
					ACCORDION.content.list.objectAt(4).handle.scope,
					() => ({ dy: 200, dx: 0 })
				);
				await settled();
	
				assert
					.dom(CustomStatusPage.applyButton.scope)
					.isNotDisabled(
						'Apply Changes button should be enabled after reordering'
					);
			});

			test('Discard modal appears when cancelling unsaved changes', async function (assert) {
				assert.expect(4);
				const ACCORDION = CustomStatusPage.accordions.objectAt(index);

				assert
					.dom(CustomStatusPage.discardModal.scope)
					.doesNotExist('Discard modal should not be present initially');

				await ACCORDION.content.list
					.objectAt(0)
					.nameField.fillIn('Updated Name');
				await CustomStatusPage.cancelButton.click();
				await settled();

				assert
					.dom(CustomStatusPage.discardModal.scope)
					.exists('Discard modal should appear on cancelling unsaved changes');

				await CustomStatusPage.discardModal.cancel.click();
				await CustomStatusPage.cancelButton.click();
				await settled();

				assert
					.dom(CustomStatusPage.discardModal.scope)
					.exists('Discard modal should reappear when cancelling again');
				await CustomStatusPage.discardModal.discard.click();

				assert
					.dom(CustomStatusPage.discardModal.scope)
					.doesNotExist('Discard modal should close after confirmation');
			});

		test('Switching tabs with unsaved changes triggers discard modal', async function (assert) {
			assert.expect(7);
			this.sinon.stub(StatusPageUtils, 'hasStatusPageAccess');
			const ACCORDION = CustomStatusPage.accordions.objectAt(index);

				await click('[data-test-id="custom-status-pane-tab"]');

				await ACCORDION.content.list.objectAt(0).colorField.fillIn('#FEFEFE');
				await ACCORDION.content.list
					.objectAt(0)
					.nameField.fillIn('New Status');

				assert.equal(
					PREVIEW.timelineList.objectAt(index).items.objectAt(0).status,
					'New Status',
					'Status should be updated'
				);
				assert.equal(
					PREVIEW.timelineList.objectAt(index).items.objectAt(0).style,
					'--timeline-list-latest-item-color: #FEFEFE',
					'Element should have the correct style'
				);

				await ACCORDION.content.list.objectAt(0).colorField.fillIn('#A7B7C7');
				assert.equal(
					PREVIEW.timelineList.objectAt(index).items.objectAt(0).style,
					'--timeline-list-latest-item-color: #A7B7C7',
					'Element should update to new style'
				);

				await click('[data-test-id="page-branding-pane-tab"]');

				assert.true(
					CustomStatusPage.discardModal.isVisible,
					'Discard modal should appear when switching tabs with unsaved changes'
				);
				await CustomStatusPage.discardModal.cancel.click();
				assert.true(
					CustomStatusPage.discardModal.isHidden,
					'Discard modal should close when cancelled'
				);

				await click('[data-test-id="page-branding-pane-tab"]');

				assert.true(
					CustomStatusPage.discardModal.isVisible,
					'Discard modal should appear when switching tabs with unsaved changes'
				);

				await CustomStatusPage.discardModal.discard.click();

				assert.true(
					CustomStatusPage.discardModal.isHidden,
					'Discard modal should close when cancelled'
				);
			});

			test(`${type} Save changes like delete, add, and edit`, async function (assert) {
				assert.expect(4);
				await click('[data-test-id="custom-status-pane-tab"]');
				const ACCORDION = CustomStatusPage.accordions.objectAt(index);
			
				assert.strictEqual(this.statusPage.disruptionStatuses.length, 20, 'Model should have 20 statuses before apply button is clicked');
				// Delete 2 items
				await ACCORDION.content.list.objectAt(9).deleteButton.click();
				await ACCORDION.content.list.objectAt(8).deleteButton.click();
				// Add 1 item
				await ACCORDION.content.addListItem.click();
				// Add value for new item
				await ACCORDION.content.list.objectAt(8).nameField.fillIn('Added Status');
				// Update value for existing item
				await ACCORDION.content.list.objectAt(3).nameField.fillIn('Modified Status');
				
				await settled();

				await CustomStatusPage.applyButton.click();

				const modifiedItem = this.statusPage.disruptionStatuses.findBy('name', 'Modified Status');
				const addedItem = this.statusPage.disruptionStatuses.findBy('name', 'Added Status');
				assert.ok(modifiedItem, 'Expected modifiedItem to be found');
				assert.ok(addedItem, 'Expected addedItem to be found');
				assert.strictEqual(this.statusPage.disruptionStatuses.length, 19, 'Total count should 19 after deleting 2 items and adding 1 item');
			});
		});

		test('Validation errors appear for invalid inputs', async function (assert) {
			assert.expect(7);
			const ACCORDION = CustomStatusPage.accordions[0];

			assert.true(
				ACCORDION.isExpanded.isPresent,
				'Accordion should expand at initialization'
			);
			assert
				.dom(CustomStatusPage.accordions.scope)
				.doesNotHaveClass('has-error-fields', 'Error icon is not added');

			await ACCORDION.content.list.objectAt(0).nameField.fillIn('');

			ACCORDION.header.click();

			await waitUntil(() => !ACCORDION.isExpanded.isPresent, { timeout: 500 });

			assert.false(
				ACCORDION.isExpanded.isPresent,
				'Accordion should be closed on click'
			);

			await CustomStatusPage.applyButton.click();
			await settled();

			// Due validation error on Apply change
			assert.true(
				ACCORDION.isExpanded.isPresent,
				'Accordion should expand on validation error'
			);
			assert
				.dom(CustomStatusPage.accordions.scope)
				.hasClass('has-error-fields', 'Error icon is added');
			assert
				.dom(ACCORDION.content.list.objectAt(0).nameField.scope)
				.hasAttribute(
					'invalid',
					'',
					'Name field should be marked invalid when empty'
				);

			await ACCORDION.content.list.objectAt(0).colorField.fillIn('#43534');

			assert
				.dom(ACCORDION.content.list.objectAt(0).nameField.scope)
				.hasAttribute(
					'invalid',
					'',
					'Invalid color input should trigger validation error'
				);
		});
	}
);
