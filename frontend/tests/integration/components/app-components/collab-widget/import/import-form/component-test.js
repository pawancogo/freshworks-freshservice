import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from "@ember/service";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { APP_LIST } from 'freshservice/constants/collaboration';
import importSlider from 'freshservice/tests/pages/components/app-components/collab-widget/import/import-slider';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { t } from 'ember-intl/test-support';
import { ERROR_TRANSLATIONS_FOR_LOOKUP  } from 'freshservice/tests/constants/freddy';

const SAMPLE_SUGGESTION_TEXT = 'sample generated text';
const THREAD_ID = '123';

const testImportFormUser = {
	privileges: ['ticket_summary_generator']
}

module('Integration | Component | app-components/collab-widget/import/import-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, ERROR_TRANSLATIONS_FOR_LOOKUP);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	const POLICY_VIONATION_ERROR = { errors: {code: 'RESPONSIBLE_AI_POLICY_VIOLATION'}, generated_text: '', tool: '', thread_id: THREAD_ID };
	const RTS_MOCK_RESPONSE_MAP = {
		'subscribed successfully': ({successCallback}) => successCallback(),
		'matching summary received': ({messageHandler}) => messageHandler({msg: JSON.stringify({"generated_text": SAMPLE_SUGGESTION_TEXT, "tool": 'ms_teams', "thread_id": THREAD_ID}) }),
		'summary generation timed out': ({messageHandler}) => messageHandler({msg: JSON.stringify({"generated_text": SAMPLE_SUGGESTION_TEXT, "tool": 'ms_teams', "thread_id": "000" }) }),
		'guardian error': ({messageHandler}) => messageHandler({ msg: JSON.stringify(POLICY_VIONATION_ERROR) })
	}

	hooks.beforeEach(async function(assert){
		this.sinon = getSinonContext();
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.thread = { id: THREAD_ID }
		this.appDetails = APP_LIST.find(app => app.key === 'ms_teams');

		class MockSocketsTicketDetailsFreddyRtsService extends Service {
			fromCache = false;
			subscribeFreddyChannel(successCallback, messageHandler) {
				RTS_MOCK_RESPONSE_MAP[this.fromCache.toLowerCase()]?.({successCallback, messageHandler});
			}

			unSubscribeFreddyChannel(callback) {
				assert.ok("Unsubscribe channel was called")
				callback?.();
			}
		}

		stubCurrentUser(testImportFormUser)

		// Ticket detail RTS service
    this.owner.register(
      "service:sockets.ticket-details-freddy-rts",
      MockSocketsTicketDetailsFreddyRtsService
    );
    this.freddyRTSService = this.owner.lookup('service:sockets.ticket-details-freddy-rts');
  });


	hooks.afterEach(async function() {
		this.owner.destroy('service:flashMessages');
		this.owner.destroy('service:sockets.ticket-details-freddy-rts');
	})

  test('It unsubscribes channel when summary generation fails', async function(assert) {
		this.freddyRTSService.fromCache = "Subscribed successfully";
		this.server.get('api/_/collaboration/123/conv-summary', {}, 500)
		this.flashMessages.danger = this.sinon.spy();
		this.collaborationService = this.owner.lookup('service:common-collaboration');

		assert.expect(2, 'unsubscribe of channel was triggered on summary geneation failure')

    await render(hbs`
			<div id="import-conv-footer"></div>
			<AppComponents::CollabWidget::Import::ImportForm
				@context="ticket"
				@contextId="INC-1"
				@appDetails={{this.appDetails}}
				@thread={{this.thread}}
				@totalCount={{20}}
				@showImportThreadForm={{false}}
				@showImportSummaryForm={{true}}
			/>`);

		await settled();
		assert.ok(this.flashMessages.danger.calledOnce, 'Error message is shown  when summary generation fails')
	})

	test('It unsubscribes channel when summary generation timesout', async function(assert) {
		this.freddyRTSService.fromCache = "Subscribed successfully";
		this.flashMessages.danger = this.sinon.spy();
		this.collaborationService = this.owner.lookup('service:common-collaboration');

		assert.expect(2, 'Unsubscribe of channel was triggered when summary generation timesout')

    await render(hbs`
			<div id="import-conv-footer"></div>
			<AppComponents::CollabWidget::Import::ImportForm
				@context="ticket"
				@contextId="INC-1"
				@appDetails={{this.appDetails}}
				@thread={{this.thread}}
				@totalCount={{20}}
				@showImportThreadForm={{false}}
				@showImportSummaryForm={{true}}
			/>`);

		await settled();
		assert.ok(this.flashMessages.danger.calledOnce, 'Error message is shown  when summary generation fails')
	})

	test('it show summary in editor when message is received from channel', async function(assert) {
		this.freddyRTSService.fromCache = "Matching summary received"

		this.owner.register('service:common-collaboration', Service.extend({
			generateThreadSummary: this.sinon.stub().returns(new Promise(() => { }))
		}));
		this.collaborationService = this.owner.lookup('service:common-collaboration');

    await render(hbs`
			<div id="import-conv-footer"></div>
			<AppComponents::CollabWidget::Import::ImportForm
				@context="ticket"
				@contextId="INC-1"
				@appDetails={{this.appDetails}}
				@thread={{this.thread}}
				@totalCount={{20}}
				@showImportThreadForm={{false}}
				@showImportSummaryForm={{true}}
			/>`);
		await waitFor('.froala-editor-container');
		assert.ok(importSlider.noteEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'Summary sent through RTS is populated');
		this.owner.destroy('service:common-collaboration');
  });

	test('it should show guardian error message in case of content policy violation', async function(assert) {
		this.freddyRTSService.fromCache = "Guardian error";

		this.flashMessages.danger = this.sinon.spy();
		this.collaborationService = this.owner.lookup('service:common-collaboration');

		assert.expect(2, 'unsubscribe of channel was triggered on summary geneation failure')

    await render(hbs`
			<div id="import-conv-footer"></div>
			<AppComponents::CollabWidget::Import::ImportForm
				@context="ticket"
				@contextId="INC-1"
				@appDetails={{this.appDetails}}
				@thread={{this.thread}}
				@totalCount={{20}}
				@showImportThreadForm={{false}}
				@showImportSummaryForm={{true}}
			/>`);

		assert.ok(this.flashMessages.danger.calledOnceWith(t('freddy_ai_common.errors.responsible_ai_policy_violation')), 'Should display content policy violation error message');
  });
});
