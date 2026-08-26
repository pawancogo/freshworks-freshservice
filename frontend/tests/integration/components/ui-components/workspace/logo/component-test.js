import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import workspaceLogo from 'freshservice/tests/pages/components/ui-components/workspace/logo';

const WORKSPACE = {
	"id": 92,
	"name": "IT Team",
	"preferences": {
		"logo_id": 3
	},
	"workspace_logo": null
};

const CLIENT = {
	id: 3,
	name: '%abc %b',
	workspace_logo: null,
}

module('Integration | Component | ui-components/workspace/logo', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	test('should render workspace logo component with logo and name', async function(assert) {
		this.workspace = WORKSPACE;
		await render(hbs`<UiComponents::Workspace::Logo @workspace={{this.workspace}}>
			<div data-test-id="ws-name">{{this.workspace.name}}</div>
		</UiComponents::Workspace::Logo>`);
		assert.ok(workspaceLogo.workspaceLogo);
		assert.ok(workspaceLogo.workspaceName);
	});

	test('MSP_ENV: should render null profile pic when invalid name is present', async function(assert) {
		this.workspace = CLIENT;
		await render(hbs`<UiComponents::Workspace::Logo @workspace={{this.workspace}} />`);
		assert.ok(workspaceLogo.workspaceLogo);
	});
});
