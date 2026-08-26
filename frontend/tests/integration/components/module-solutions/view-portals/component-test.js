import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

const PORTAL_OPTIONS = [
	{ id: 1, label: 'Main Portal', logo: null },
	{ id: 2, label: 'HR Portal', logo: 'http://example.com/logo.png' }
];

module('Integration | Component | module-solutions/view-portals', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it toggles portal list visibility on click', async function (assert) {
		assert.expect(4);
		this.set('portalOptions', PORTAL_OPTIONS);
		this.set('label', 'View portals');

		await render(hbs`
			<ModuleSolutions::ViewPortals
				@label={{this.label}}
				@portalOptions={{this.portalOptions}}
			/>
		`);

		assert.dom('[data-test-id="view-portals"]').exists('view-portals component is rendered');
		assert.dom('.portal-list-container').doesNotExist('portal list is hidden by default');

		await click('[data-test-id="view-portals-toggle"]');

		assert.dom('.portal-list-container').exists('portal list is visible after click');

		await click('[data-test-id="view-portals-toggle"]');

		assert.dom('.portal-list-container').doesNotExist('portal list is hidden after second click');
	});
});
