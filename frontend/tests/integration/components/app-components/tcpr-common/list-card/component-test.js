import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import ListCard from 'freshservice/tests/pages/components/app-components/tcpr-common/list-card/card';
import TimeUtil from 'freshservice/utils/time-util';
const Card = create(ListCard);
module(
	'Integration | Component | app-components/tcpr-common/list-card',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.moment = this.owner.lookup('service:moment');
			let sinon = getSinonContext();
			await this.store.findAll('workspace');
			let workspace = this.store.peekRecord('workspace', 8);
			let change = this.server.create(
				'change',
				{
					workspace_id: workspace.id,
				},
				'withRequester'
			);

			let model = await this.store.findRecord('change', change.id, {
				include: 'requester',
			});

			this.setProperties({
				moduleName: 'change',
				cardItem: model,
				workspace,
				toggleSuggestion: sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
        <AppComponents::TcprCommon::ListCard
					@cardItem={{this.cardItem}}
					@moduleName={{this.moduleName}}
				/>`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.ok(Card.isVisible, 'The card is rendered');
			assert.ok(Card.cardImg.isVisible, 'The card image is rendered');
			assert.ok(Card.cardInfo.isVisible, 'The card content is rendered');
			assert.ok(
				this.workspace.name.includes(Card.cardInfo.workspaceLogo.text),
				'Workspace logo is rendered'
			);
			assert.equal(
				Card.cardInfo.displayId.text,
				`#${this.cardItem.humanDisplayId}`,
				'The display ID is rendered'
			);
			assert.equal(
				Card.cardInfo.subjectText.text,
				this.cardItem.subject,
				'The subject is rendered'
			);
			assert.equal(
				Card.cardDetails.requesterName.text,
				this.cardItem.requester.name,
				'The requester name is rendered'
			);
			assert.equal(
				Card.cardDetails.createdAtTime.text,
				TimeUtil.getRelativeDateFromNow(this.cardItem.createdAt, this.moment),
				'The creation time is rendered'
			);
			assert.equal(
				Card.cardStats.priorityValue.text,
				this.cardItem.priorityName,
				'The priority is rendered'
			);
		});

		test('it yields content for the list card', async function (assert) {
			await renderComponent();
			
			// Assert
			assert.ok( 
				Card.primaryAction.isVisible,
				'The primary action is rendered'
			);
		});
	}
);
