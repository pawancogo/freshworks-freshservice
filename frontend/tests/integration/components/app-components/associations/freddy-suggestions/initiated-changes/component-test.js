import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupIntl, t } from 'ember-intl/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	associateChangesEndpoint,
	ERRORS,
} from 'freshservice/tests/integration/helpers/associations/index';
import { getInitiatedChangesData } from 'freshservice/tests/integration/helpers/associations/freddy-suggestions';
import InitiatedChanges from 'freshservice/tests/pages/components/app-components/associations/freddy-suggestions/initiated-changes/changes';
import SummaryCarousel from 'freshservice/tests/pages/components/app-components/summary-carousel';

const TEST_USER = {
	scoped_privileges: {
		0: ['initiating_change_suggester', 'edit_ticket_properties'],
		1: [],
		2: [],
		3: [],
	},
};

const TEST_ACCOUNT = {
	features: ['predictive_intelligence'],
	isFreddyCopilotEnabled: true,
	isSimilarIncidentSuggesterEnabled: true,
	hasFreddyConfig: () => true,
	isMultiWorkspaceMode: true,
};

const initiatedChanges = create(InitiatedChanges);

async function setupData() {
	let sinon = getSinonContext();
	let { parentModel, associationConfig } = await getInitiatedChangesData.call(this);
	let getModuleAssociationConfigStub = sinon.stub().callsFake((moduleType) => {
		return associationConfig.find(
			(config) => config.subModuleType === moduleType
		);
	});

	//eslint-disable-next-line
	let router = this.owner.lookup('router:main');
	router.currentRoute = {
		queryParams: {
			scroll_to_section: 'freddy-rca'
		}
	};

	router.setupRouter();

	this.setProperties({
		moduleComponent:
			'app-components/associations/freddy-suggestions/initiated-changes',
		model: parentModel,
		moduleType: 'change_cause',
		linkAssociateItem: sinon.spy(),
		getModuleAssociationConfig: getModuleAssociationConfigStub,
		processedItemsMap: {},
		clearProcessedItemsMap: sinon.spy(),
		dangerFlashSpy: spyFlashMessage('danger'),
	});
}

module(
	'Integration | Component | app-components/associations/freddy-suggestions/initiated-changes',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupIntl(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			stubCurrentUser(TEST_USER);

			await setupData.call(this);
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
           {{component
				this.moduleComponent
				model=this.model
				linkAssociateItem=this.linkAssociateItem
				moduleAssociationConfig=(compute this.getModuleAssociationConfig this.moduleType)
				processedItemsData=(get this.processedItemsMap this.moduleType)
				clearProcessedItemsMap=this.clearProcessedItemsMap
			}}
`);
		}

		test('it renders the component', async function (assert) {
			await renderComponent();
			// Assert
			assert.ok(initiatedChanges.isVisible);
		});

		test('it displays the empty state when there are no suggestions', async function (assert) {
			this.server.emptySuggestions = true;
			await renderComponent();
			assert.ok(initiatedChanges.emptyState.isVisible);
		});

		test('it displays the freddy related change suggestions with bulk actions', async function (assert) {
			await renderComponent();
			// Assert
			assert.ok(initiatedChanges.actionsBar.bulkActions.isVisible);
			assert.equal(
				initiatedChanges.listCards.length,
				5,
				'Totally 5 tcpr cards are rendered'
			);
			assert.ok(
				initiatedChanges.actionsBar.isVisible,
				'Actions bar is visible'
			);
			assert.ok(
				initiatedChanges.actionsBar.selectAll.isVisible,
				'Select all checkbox is visible'
			);
			assert.ok(
				initiatedChanges.listCards.objectAt(0).selectCheckbox.isVisible,
				'Select checkbox is visible'
			);
			assert.ok(
				initiatedChanges.showOlderChangesBtn.isVisible,
				'Show older changes button is visible'
			);
			await initiatedChanges.showOlderChangesBtn.click();
			assert.equal(
				initiatedChanges.listCards.length,
				6,
				'Totally 6 tcpr cards are rendered'
			);
		});

		test('it handles selecting cards and select all toggle correctly', async function (assert) {
			assert.expect(12);
			await renderComponent();
			await initiatedChanges.actionsBar.selectAll.checkbox.click();
			initiatedChanges.listCards.forEach((card, index) => {
				assert.ok(
					card.selectCheckbox.checked,
					`Card ${index + 1} checkbox is selected`
				);
			});
			await initiatedChanges.actionsBar.selectAll.checkbox.click();
			initiatedChanges.listCards.forEach((card, index) => {
				assert.notOk(
					card.selectCheckbox.checked,
					`Card ${index + 1} checkbox is not selected`
				);
			});
			await initiatedChanges.listCards.objectAt(1).selectCheckbox.click();
			assert.ok(
				initiatedChanges.actionsBar.selectAll.checkbox.indeterminate,
				'Select all checkbox is indeterminate'
			);
			await initiatedChanges.listCards.objectAt(1).selectCheckbox.click();
			assert.notOk(
				initiatedChanges.actionsBar.selectAll.checkbox.indeterminate,
				'Select all checkbox is not indeterminate'
			);
		});

		test('it should associate selected suggestion to ticket', async function (assert) {
			associateChangesEndpoint.call(this);
			let successFlashSpy = spyFlashMessage('success');
			await renderComponent();
			await initiatedChanges.listCards.objectAt(0).selectCheckbox.click();

			// Assert
			assert.ok(
				initiatedChanges.actionsBar.bulkActions.addAsInitiatedChangeBtn
					.isVisible,
				'Add as initiated change button is visible'
			);
			await initiatedChanges.actionsBar.bulkActions.addAsInitiatedChangeBtn.click();
			let expectedMessage = t('fs.freddy_suggestions.changes.associate_success', {
				count: 1
			});	
			assert.ok(
				await successFlashSpy.calledWithExactly(expectedMessage),
				'Selected change associated successfully'
			);
		});

		test('it handles API failure for associated changes with invalid value', async function (assert) {
			this.server.invalidValueError = true;
			associateChangesEndpoint.call(this);
			await renderComponent();
			await initiatedChanges.listCards.objectAt(0).selectCheckbox.click();
			await initiatedChanges.actionsBar.bulkActions.addAsInitiatedChangeBtn.click();

			// Assert
			assert.ok(
				await this.dangerFlashSpy.calledWithExactly(ERRORS[0].message),
				'Throw invalid value error'
			);
		});

		test('it handles server error for associating changes ', async function (assert) {
			this.server.serverError = true;
			associateChangesEndpoint.call(this);
			await renderComponent();
			await initiatedChanges.listCards.objectAt(0).selectCheckbox.click();
			await initiatedChanges.actionsBar.bulkActions.addAsInitiatedChangeBtn.click();
			// Assert
			assert.ok(
				await this.dangerFlashSpy.calledWithExactly(
					t('fs.errors.something_went_wrong')
				),
				'Throw internal server error'
			);
		});

		test('should throw internal server error', async function (assert) {
			this.server.internalServerError = true;
			await renderComponent();
			// Assert
			assert.ok(
				await this.dangerFlashSpy.calledWithExactly(
					t('fs.errors.something_went_wrong')
				),
				'Throw internal server error'
			);
		});

		test('should open summary navigation sidemodal after clicking the list card link', async function (assert) {
			await renderComponent();

			await initiatedChanges.listCards.objectAt(0).link.click();

			assert.ok(
				SummaryCarousel.isVisible,
				'Summary navigation side modal is opened after clicking list card item'
			);
		});
	}
);
