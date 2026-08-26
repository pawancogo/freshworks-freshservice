import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import AGGREGATION_INTERVAL_PAGE from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/advanced-settings/aggregation-interval';

module('Integration | Component | admin | itom | alert-integrations | integrations | advanced-settings | aggregation-interval', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
		});

		hooks.afterEach(function () {
			this.owner.destroy('service:store');
		});

		test('should handle the input changes properly', async function (assert) {
			let stub = sinon.stub();
			const record = this.server.create('integration');
			const integration = await this.store.findRecord('integration', record.id);
			this.setProperties({
				advancedSettings: integration.advanced_settings,
				updateAggregationInterval: stub,
			});
			await render(hbs`
				<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool::AdvancedSettings::AggregationInterval
					@hideLabel							= {{true}}
					@advancedSettingsData				=	{{this.advancedSettings}}
					@updateAggregationInterval	=	{{this.updateAggregationInterval}}
				/>`);

			await AGGREGATION_INTERVAL_PAGE.fillAggregationInterval('100');
			assert.equal(
				AGGREGATION_INTERVAL_PAGE.errorMsg,
				'This field must be less than or equal to 30',
				'Error msg is displayed properly'
			);
			await AGGREGATION_INTERVAL_PAGE.fillAggregationInterval('0');
			assert.equal(
				AGGREGATION_INTERVAL_PAGE.errorMsg,
				'This field must be greater than or equal to 1',
				'Error msg is displayed properly'
			);
			await AGGREGATION_INTERVAL_PAGE.fillAggregationInterval('20');
			assert.equal(stub.getCall(0).args[0].aggregation_interval, 20);
		});
	}
);
