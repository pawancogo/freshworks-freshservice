import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';
import ItemDescriptionPage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/item/description'

const MOCK_DATA = {
		cannedResponseDetailId: 2
}

module('Integration | Component | module-tickets | common | canned-response | item | description', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		test('Should fetch canned response and render elements', async function(assert) {
				const canned_response = cannedResponsesWithDetails.find((elem) => elem.id === MOCK_DATA.cannedResponseDetailId);

				setProperties(this, { id: MOCK_DATA.cannedResponseDetailId });
				await render(hbs`<ModuleTickets::Common::CannedResponse::Item::Description @id={{this.id}}  />`);

				assert.ok(ItemDescriptionPage.descriptionRichBodyVisible);
				assert.ok(ItemDescriptionPage.attachedFiles, canned_response.attachments.length);
				assert.equal(ItemDescriptionPage.getDescriptionText(), htmlSafe(canned_response.content_html));
		});
});
