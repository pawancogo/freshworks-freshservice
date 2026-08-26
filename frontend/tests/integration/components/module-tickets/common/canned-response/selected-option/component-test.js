import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import SelectedOptionPage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/selected-option'

const MOCK_DATA = {
		options: [{
				name: 'Personal',
				responses_count: 5,
				workspace: 'Work',
		}, {
				workspace_name: 'Work',
				name: 'Personal',
				responses_count: 2
		}]
}

module('Integration | Component | module-tickets | common | canned-response | selected-option', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		test('Should render component with workspace text', async function(assert) {
				const option = MOCK_DATA.options[0];
				setProperties(this, { option });

				await render(hbs`<ModuleTickets::Common::CannedResponse::SelectedOption @option={{option}}  />`);
				assert.equal(SelectedOptionPage.text, `${option.workspace} / ${option.name} (${option.responses_count})`)
		});

		test('Should render component with workspace_name text', async function(assert) {
				const option = MOCK_DATA.options[1];
				setProperties(this, { option });

				await render(hbs`<ModuleTickets::Common::CannedResponse::SelectedOption @option={{option}}  />`);
				assert.equal(SelectedOptionPage.text, `${option.workspace_name} / ${option.name} (${option.responses_count})`)
		})
});
