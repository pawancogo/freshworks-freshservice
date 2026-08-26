import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent } from '@ember/test-helpers';
import Response from 'ember-cli-mirage/response';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import sinon from 'sinon';

module(
	'Integration | Component | module-clients/details/contacts/merge',
	function (hooks) {
		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);

		hooks.beforeEach(function () {
			this.setProperties({
				primaryContactId: 1,
				secondaryContactId: 2,
				model: {
					id: 1,
					name: 'Primary Contact',
					avatar_url: 'primary-avatar.png',
					primaryEmail: 'primary@example.com',
					locationName: 'Primary Location',
				},
				clientId: 123,
				toggleModal: sinon.spy(),
				onModelClose: sinon.spy(),
			});

			let requestHandlerStub = sinon.stub().returns({
				results: [
					{
						id: 2,
						value: 'Secondary Contact 1',
						email: 'secondary1@example.com',
					},
					{
						id: 3,
						value: 'Secondary Contact 2',
						email: 'secondary2@example.com',
					},
				],
			});
			this.server.get(
				'/api/_/search/autocomplete/requesters',
				requestHandlerStub
			);
		});

		async function renderComponent() {
			await render(hbs`
				<ModuleClients::Details::Contacts::Merge
					@model={{this.model}}
					@clientId={{this.clientId}}
					@toggleModal={{this.toggleModal}}
					@onModelClose={{this.onModelClose}}
				/>
            `);
		}

		test('MSP_ENV: it allows searching and selecting secondary contacts', async function (assert) {
			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');

			assert.equal(
				Contacts.searchResultsContactCards.length,
				2,
				'Search results are displayed'
			);
			assert.equal(
				Contacts.selectedContactCards.length,
				1,
				'Only primary contact is selected'
			);
			assert.equal(
				Contacts.selectedContactCards[0].name,
				'Primary Contact',
				'Primary contact is displayed first'
			);

			await Contacts.searchResultsContactCards[0].clickAddButton();

			assert.equal(
				Contacts.selectedContactCards.length,
				2,
				'Secondary contact is added'
			);
			assert.equal(
				Contacts.selectedContactCards[1].name,
				'Secondary Contact 1',
				'Secondary contact name is displayed'
			);
		});

		test('MSP_ENV: it allows removing selected contacts', async function (assert) {
			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');
			await Contacts.searchResultsContactCards[0].clickAddButton();

			assert.equal(
				Contacts.selectedContactCards.length,
				2,
				'Secondary contact is added'
			);
			assert.ok(
				Contacts.selectedContactCards[0].removeButtonExists,
				'Remove button exists for primary contact'
			);
			assert.ok(
				Contacts.selectedContactCards[1].removeButtonExists,
				'Remove button exists for secondary contact'
			);

			await Contacts.selectedContactCards[1].clickRemoveButton();
			assert.equal(
				Contacts.selectedContactCards.length,
				1,
				'Secondary contact is removed'
			);
			assert.equal(
				Contacts.selectedContactCards[0].name,
				'Primary Contact',
				'Primary contact is displayed first'
			);
		});

		test('MSP_ENV: it allows clearing the input', async function (assert) {
			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');

			assert.equal(
				Contacts.selectedContactCards.length,
				1,
				'Secondary contact is added'
			);
			assert.equal(
				Contacts.searchResultsContactCards.length,
				2,
				'Two search results are displayed'
			);

			await Contacts.clickClearContactMergeSearchInput();

			assert.equal(
				Contacts.searchResultsContactCards.length,
				0,
				'Search results are cleared'
			);
		});

		test('MSP_ENV: it displays the confirmation screen', async function (assert) {
			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');
			await Contacts.searchResultsContactCards[0].clickAddButton();

			assert.equal(
				Contacts.selectedContactCards.length,
				2,
				'Secondary contact is added'
			);

			await Contacts.clickOutside();

			await Contacts.clickContactMergeReviewButton();

			assert.equal(
				Contacts.reviewSecondaryContactCards.length,
				1,
				'Only one secondary contact is displayed in review screen'
			);
			assert.equal(
				Contacts.reviewPrimaryContactCard.name,
				'Primary Contact',
				'Primary contact name is displayed'
			);
		});

		test('MSP_ENV: it handles merge success merge contact 2 with 1', async function (assert) {
			let mergeHandlerStub = sinon.stub().returns(Promise.resolve({}));
			this.server.put('/api/_/requesters/:id/merge', mergeHandlerStub);
			const successToastSpy = spyFlashMessage('success');

			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');
			await Contacts.searchResultsContactCards[0].clickAddButton();

			assert.equal(
				Contacts.selectedContactCards.length,
				2,
				'Secondary contact is added'
			);
			await Contacts.clickOutside();

			await Contacts.clickContactMergeReviewButton();

			assert.equal(
				Contacts.reviewSecondaryContactCards.length,
				1,
				'Only one secondary contact is displayed in review screen'
			);

			await Contacts.clickContactMergeActionButton();
			let mergeCall = mergeHandlerStub.getCall(0).args[1];
			assert.equal(
				mergeCall.params.id,
				this.primaryContactId,
				'Primary contact ID is passed in URL'
			);
			assert.equal(
				mergeCall.queryParams.secondary_requesters,
				this.secondaryContactId,
				'should call with secondary_requesters=2 in the queryParams'
			);
			assert.equal(mergeCall.method, 'PUT', 'Request method is PUT');
			assert.ok(
				successToastSpy.calledWith(
					this.intl.t('fs.clients.contact.merge_contact_success')
				),
				'Success message is displayed'
			);
		});

		test('MSP_ENV: it handles merge failure', async function (assert) {
			this.server.put('/api/_/requesters/:id/merge', {}, 500);
			const dangerToasterSpy = spyFlashMessage('danger');

			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');
			await Contacts.searchResultsContactCards[0].clickAddButton();

			assert.equal(
				Contacts.selectedContactCards.length,
				2,
				'Secondary contact is added'
			);
			await Contacts.clickOutside();

			await Contacts.clickContactMergeReviewButton();

			assert.equal(
				Contacts.reviewSecondaryContactCards.length,
				1,
				'Only one secondary contact is displayed in review screen'
			);

			await Contacts.clickContactMergeActionButton();
			assert.ok(
				dangerToasterSpy.calledWith(
					this.intl.t('fs.clients.contact.merge_contact_failure')
				),
				'error message is displayed'
			);
		});

		test('MSP_ENV: it should render merge contact limit error', async function (assert) {
			this.server.put('/api/_/requesters/:id/merge', () => {
				return new Response(500, {}, {
					description: 'Validation Failed',
					errors: [
						{ message: 'Cannot add more than 5 emails.', code: 'email_limit' },
					],
				});
			});
			const dangerToasterSpy = spyFlashMessage('danger');

			await renderComponent();

			await Contacts.fillContactMergeSearchInput('Secondary');
			await triggerEvent('.ember-power-select-trigger input', 'input');
			await Contacts.searchResultsContactCards[0].clickAddButton();
			await Contacts.clickOutside();

			await Contacts.clickContactMergeReviewButton();

			await Contacts.clickContactMergeActionButton();
			assert.ok(
				dangerToasterSpy.calledWith(
					this.intl.t('fs.clients.contact.merge_contact_failure_with_limit', {
						count: 5
					})
				),
				'Renders merge contact limit error message'
			);
		});

		test('MSP_ENV: it calls the onModelClose action when canceling the modal', async function (assert) {
			await renderComponent();

			await Contacts.clickCloseContactMergeModalButton();
			assert.ok(this.onModelClose.calledOnce, 'onModelClose action is called');
		});
	}
);
