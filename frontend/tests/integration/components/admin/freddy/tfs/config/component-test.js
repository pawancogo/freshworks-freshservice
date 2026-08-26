import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find, findAll, click, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | admin/freddy/tfs/config', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	test('check tfs flow', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		let fetchStub = stubFetch();
		fetchStub
			.withArgs('ticket_field_suggester/fetch_fields').returns(Promise.resolve({
				"tfs_enabled":true,
				"fields":[
					{"id":"category","name":"Category","checked":true,"disabled":false,"message":"","label":"Category","current_confidence":90,"prediction_accuracy":null,"feedback_accuracy":67},
					{"id":"priority","name":"Priority","checked":true,"disabled":true,"message":"Priority Matrix is turned on. Ticket's priority will be set by the Priority Matrix","label":"Priority"},
					{"id":"urgency","name":"Urgency","checked":true,"disabled":false,"message":"","label":"Urgency"},
					{"id":"sub_category","name":"Sub-Category","checked":true,"disabled":false,"message":"","label":"Sub-Category","current_confidence":80,"prediction_accuracy":null,"feedback_accuracy":33},
					{"id":"group_id","name":"Group","checked":false,"disabled":false,"message":"","label":"Group","current_confidence":95,"prediction_accuracy":null,"feedback_accuracy":53},
					{"id":"impact","name":"Impact","checked":false,"disabled":false,"message":"Impact of the associated asset(s) will be carried forward to the Ticket","label":"Impact"},
					{"id":"item_category","name":"Item","checked":false,"disabled":false,"message":"","label":"Item","current_confidence":85,"prediction_accuracy":null,"feedback_accuracy":20}
				]
			}));
		await render(hbs`<Admin::Freddy::Tfs::Config></Admin::Freddy::Tfs::Config>`);
		assert.equal(findAll('[data-test-result="field"]').length, 7);
	});
});
