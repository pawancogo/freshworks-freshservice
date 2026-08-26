import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import alertsTab from 'freshservice/tests/pages/components/module-tickets/tabs/alert';

module('Integration | Component | module-tickets | details | tabs | alerts | header', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should render header with count', async function (assert) {
		const COUNT = 15;
		this.setProperties({ count: COUNT });
		await render(hbs`
						<ModuleTickets::Details::Tabs::Alerts::Header 
							@count							=	{{this.count}}
							@headerTitle        = {{'fs.tickets.tabs.archived_alerts'}}
							/>`);
		assert.equal(alertsTab.listHeaderCount.text, COUNT, 'Alerts count is rendered as expected');
		assert.equal(alertsTab.listHeader.text, this.intl.t("fs.tickets.tabs.archived_alerts"), 'Alerts count header is translated as expected');

	});


	test('it should render header with without count', async function (assert) {
		await render(hbs`<ModuleTickets::Details::Tabs::Alerts::Header 
				@headerTitle        = {{'fs.tickets.tabs.alerts'}}
				/>`);
		assert.notOk(alertsTab.listHeaderCount.isPresent, 'Alerts count is not rendered as expected');
		assert.equal(alertsTab.listHeader.text, this.intl.t("fs.tickets.tabs.alerts"), 'Alerts count header is translated as expected');
	});
}
);
