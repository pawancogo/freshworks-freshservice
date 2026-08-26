import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { getInitiatedChangesData } from 'freshservice/tests/integration/helpers/associations/freddy-suggestions';
import FreddySuggestions from 'freshservice/tests/pages/components/app-components/associations/freddy-suggestions/suggestions';

const TEST_USER = {
	scoped_privileges: {
		0: ['initiating_change_suggester', 'view_changes'],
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

const freddySuggestions = create(FreddySuggestions);

module(
	'Integration | Component | app-components/associations/freddy-suggestions',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			stubCurrentUser(TEST_USER);

			let sinon = getSinonContext();
			let { parentModel, associationConfig } = await getInitiatedChangesData.call(
				this
			);

			this.setProperties({
				moduleName: 'ticket',
				model: parentModel,
				associationConfig,
				processedItemsMap: {},
				linkAssociateItem: sinon.spy(),
				clearProcessedItemsMap: sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::Associations::FreddySuggestions
			@moduleName={{this.moduleName}}
			@model={{this.model}}
			@linkAssociateItem={{this.linkAssociateItem}}
			@associationConfig={{this.associationConfig}}
			@processedItemsMap={{this.processedItemsMap}}
			@clearProcessedItemsMap={{this.clearProcessedItemsMap}}
		/>
`);
		}

		test('it renders', async function (assert) {
			await renderComponent();
			assert.ok(
				freddySuggestions.isVisible,
				'Freddy suggestions component is visible'
			);
		});

		test('should render freddy suggestions for incidents', async function (assert) {
			let { parentModel, associationConfig } = await getInitiatedChangesData.call(
				this,
				{ type: 'Incident' }
			);

			this.setProperties({
				moduleName: 'ticket',
				model: parentModel,
				associationConfig,
			});

			await renderComponent();

			assert.ok(
				freddySuggestions.suggestionsContent.isVisible,
				'freddy suggestions is visible'
			);
		});

		test('should render freddy suggestions for major incidents', async function (assert) {
			let { parentModel, associationConfig } = await getInitiatedChangesData.call(
				this,
				{ type: 'Major Incident' }
			);

			this.setProperties({
				moduleName: 'ticket',
				model: parentModel,
				associationConfig,
			});

			await renderComponent();

			assert.ok(
				freddySuggestions.suggestionsContent.isVisible,
				'freddy suggestions is visible'
			);
		});

		test('should not render freddy suggestions for service requests', async function (assert) {
			let { parentModel, associationConfig } = await getInitiatedChangesData.call(
				this,
				{ type: 'Service Request' }
			);

			this.setProperties({
				moduleName: 'ticket',
				model: parentModel,
				associationConfig,
			});
			await renderComponent();

			assert.notOk(
				freddySuggestions.suggestionsContent.isVisible,
				'freddy suggestions is not visible'
			);
		});
	}
);
