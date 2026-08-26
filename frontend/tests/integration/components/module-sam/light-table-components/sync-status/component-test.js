import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

module(
		'Integration | Component | module-sam | light-table-components | sync-status',
		function(hooks) {
			setupRenderingTest(hooks);
			setupMirage(hooks);
			setupTranslations(hooks);
			setupSinonSandbox(hooks);

			hooks.beforeEach(async function() {
				this.setProperties({
					value: {
						overallStatus: 'IN_PROGRESS', hasSyncStatus: true,
					}, column: {
						svgMapping: {
							IN_PROGRESS: 'refresh-combined',
							SUCCESS: 'green-circle-tick',
							FAILED: 'cross-red',
							INCOMPLETE: 'cross-red',
						}, badgeMapping: {
							IN_PROGRESS: 'blue',
							SUCCESS: 'success',
							FAILED: 'error',
							INCOMPLETE: 'error',
						}, transKeysForHeader: {
							IN_PROGRESS: 'fs.applications.new_insights.hover_views.in_progress',
							SUCCESS: 'fs.applications.new_insights.hover_views.success',
							FAILED: 'fs.applications.new_insights.hover_views.failed',
							INCOMPLETE: 'fs.applications.new_insights.hover_views.failed',
						},
					},
				});
			});

			test('it should render grey icon when hasSyncStatus is false', async function(assert) {
				this.set('value', {});
				this.set('column.isLoaded', true);

				await render(hbs`<ModuleSam::LightTableComponents::SyncStatus
					@value={{this.value}}
					/>`);
				assert.equal(samList.statusIconClass, 'status-icon grey-icon shimmer-animation');
			});

			test('it renders appropriate icons and hovercard based on Mapping', async function(assert) {
				this.set('value', {
					overallStatus: 'IN_PROGRESS',
					hasSyncStatus: true,
				});

				await render(hbs`<ModuleSam::LightTableComponents::SyncStatus
					@value={{this.value}}
					@column={{this.column}}
					/>`);

				assert.equal(samList.statusIconClass, 'status-icon refresh-combined');

				this.set('value', {
					overallStatus: 'FAILED',
					hasSyncStatus: true,
				});
				assert.equal(samList.statusIconClass, 'status-icon cross-red');

				this.set('value', {
					overallStatus: 'SUCCESS',
					hasSyncStatus: true,
				});
				assert.equal(samList.statusIconClass, 'status-icon green-circle-tick');

				this.set('value', {
					overallStatus: 'INCOMPLETE',
					hasSyncStatus: true,
				});
				assert.equal(samList.statusIconClass, 'status-icon cross-red');
			});
});
