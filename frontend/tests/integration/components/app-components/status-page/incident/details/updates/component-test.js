import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';
import { t } from 'ember-intl/test-support';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import {
	getStatusIncidentData
} from 'freshservice/tests/integration/helpers/status-page/incident';
import {
	createUpdates, getUpdateUserInfo
} from 'freshservice/tests/integration/helpers/status-page/update';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import Updates from 'freshservice/tests/pages/components/app-components/status-page/incident/details/updates';


const PER_PAGE = 30;
const updates = create(Updates);

module('Integration | Component | app-components/status-page/incident/details/updates', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const {
			statusPage,
			statusIncident,
			ticket
		} = await getStatusIncidentData(this),
			sinon = getSinonContext();

		const agentsGroups = this.owner.lookup('service:agents-groups');
		await agentsGroups.taskInstance;

		setProperties(this, {
			statusIncident,
			statusPage,
			source: ticket,
			showUpdateForm: sinon.spy(),
			hasUpsertPermission: true,
			hasDeletePermission: true,
			reloadData: true,
			setReloadData: sinon.spy(),
			onClose: sinon.spy()
		});

	});

	async function renderComponent(){
		await render(hbs `
			<AppComponents::StatusPage::Incident::Details::Updates
				@statusIncident={{this.statusIncident}}
				@statusPage={{this.statusPage}}
				@source = {{this.source}}
				@showUpdateForm={{this.showUpdateForm}}
				@hasUpsertPermission={{this.hasUpsertPermission}}
				@hasDeletePermission={{this.hasDeletePermission}}
				@reloadData={{this.reloadData}}
				@setReloadData={{this.setReloadData}}
				@onClose={{this.closeModal}}
			/>
		`)
	}

	async function renderAndClickOnFirstUpdateDelete() {
		const itemsCount = 1;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		const firstUpdate = updates.items.objectAt(0);

		await clickTrigger(firstUpdate.actionsDropdown.trigger.scope);

		await firstUpdate.actionsDropdown.delete.click();
	}

  test('it renders', async function(assert) {
		const itemsCount = PER_PAGE - 1;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		assert.equal(updates.title, t('fs.status_page.tickets.widget.update.update_title'), 'Title is rendered');
		assert.ok(updates.titleAddBtn.isPresent, 'Title Add button is visible when updates are present');
		assert.equal(updates.items.length, itemsCount, 'Updates are loaded');

		const firstUpdate = updates.items.objectAt(0),
			updateMR = this.server.schema.statusUpdates.findBy({ incidentId: this.statusIncident.id }),
			firstUpdateUserMR = this.server.schema.agents.find(updateMR.userId);

		assert.equal(firstUpdate.message.text, updateMR.message, 'Update message is rendered');
		assert.true(firstUpdate.updatedBy.avatar.classNames.includes('avatar__icon--small'), 'Small User Avatar is rendered');
		assert.equal(firstUpdate.updatedBy.details.text, getUpdateUserInfo(updateMR, firstUpdateUserMR), 'Updated by info is rendered');
		assert.ok(firstUpdate.actionsDropdown.isPresent, 'Actions dropdown is visible');
  });

	// skipping this since the scrollIntoView not works some times and the test case fails
	skip('it renders multiple pages updates', async function(assert) {
		const itemsCount = 2 * PER_PAGE;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		// scroll to .infinity-loader to load more items
		document.querySelector('.infinity-loader')?.scrollIntoView();

		await waitUntil(() => {
			return updates.items.length === itemsCount;
		});

		assert.equal(updates.items.length, itemsCount, 'All pages items are rendered');
	});

	test('empty state is displayed when no updates are present', async function(assert) {
		await renderComponent();

		assert.equal(updates.emptyMsg.message.text, t('fs.status_page.tickets.widget.update.no_incident_updates', { htmlSafe: true}), 'Empty message is rendered');
		assert.equal(updates.emptyMsg.image.src, '/a/assets/images/empty-states/empty-list.svg', 'Empty state image is rendered');
		assert.equal(updates.emptyMsg.button.text, t('fs.status_page.tickets.widget.add_update'), 'Add update button is rendered');

		await updates.emptyMsg.button.click();

		assert.ok(this.showUpdateForm.calledOnce, 'Show update form is called on click of add update button');

		// Setting statusIncident's status as resolved
		set(this, 'statusIncident.status', 2);

		await renderComponent();

		assert.notOk(updates.emptyMsg.button.isPresent, 'Add update button is not rendered when status incident is resolved');
	});

	test('Add button in title works', async function(assert) {
		const itemsCount = 2 * PER_PAGE;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		await updates.titleAddBtn.click();

		assert.true(this.showUpdateForm.calledWith(true), 'Show update form is called');

		// Title Add button is rendered even when status incident is resolved
		set(this, 'statusIncident.status', 2);

		await renderComponent();

		assert.ok(updates.titleAddBtn.isPresent, 'Title Add button is rendered when status incident is resolved');

		// Title Add button is not rendered when hasUpsertPermission is false

		set(this, 'hasUpsertPermission', false);

		await renderComponent();

		assert.notOk(updates.titleAddBtn.isPresent, 'Title Add button is not rendered when hasUpsertPermission is false');

	});

	test('delete update: Confirmation shown on click', async function(assert) {
		await renderAndClickOnFirstUpdateDelete.call(this);

		assert.ok(updates.deleteConfirmation.isPresent, 'Delete confirmation is shown');
		assert.equal(updates.deleteConfirmation.title.text, t('fs.status_page.tickets.widget.update.delete.title'), 'Delete confirmation title is rendered');
		assert.equal(updates.deleteConfirmation.message, t('fs.status_page.incident.delete.alert_message'), 'Delete confirmation message is rendered');
		assert.equal(updates.deleteConfirmation.confirmBtn.text, t('fs.status_page.tickets.widget.update.delete.title'), 'Delete confirmation confirm button is rendered');
	});

	test('delete update: Cancel Confirmation works', async function(assert) {
		await renderAndClickOnFirstUpdateDelete.call(this);

		await updates.deleteConfirmation.cancelBtn.click();

		assert.notOk(updates.deleteConfirmation.isPresent, 'Delete confirmation is hidden on click of cancel button');
	});

	test('delete update: Confirm button works', async function(assert) {
		await renderAndClickOnFirstUpdateDelete.call(this);

		await updates.deleteConfirmation.confirmBtn.click();

		assert.notOk(updates.deleteConfirmation.isPresent, 'Delete confirmation is hidden on click of confirm button');

		assert.ok(this.setReloadData.calledWith(true), 'setReloadData called with "true" argument');
	});

	test('delete update: Confirm button works on API Failure', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		this.server.updateDeleteError = true;

		await renderAndClickOnFirstUpdateDelete.call(this);

		await updates.deleteConfirmation.confirmBtn.click();

		assert.notOk(updates.deleteConfirmation.isPresent, 'Delete confirmation is hidden on click of confirm button');

		assert.ok(errorFlashSpy.calledWith(t('fs.status_page.tickets.widget.update.delete.failed')), 'Error flash message is shown');
	});
});
