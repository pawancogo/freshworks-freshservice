import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getContrastingBackgroundWithOpacity } from 'freshservice/utils/modules/status-page/update';
module(
	'Integration | Component | app-components/status-page/updates/status',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('it renders the status name and applies correct styles', async function (assert) {
			assert.expect(2);

			// Mock model data
			this.set('model', {
				status: {
					get(prop) {
						return prop === 'name' ? 'Active' : '#FF5733';
					},
				},
			});

			// Render component
			await render(
				hbs`<AppComponents::StatusPage::Updates::Status @model={{this.model}} />`
			);

			// Verify status name
			assert
				.dom('[data-test-id="status"]')
				.hasText('Active', 'Displays correct status name');

			// Verify styles applied
			const borderColor = getContrastingBackgroundWithOpacity('#FF5733', 0.4);
			const backGroundColor = getContrastingBackgroundWithOpacity(
				'#FF5733',
				0.1
			);
			const expectedStyle = `color: #FF5733;\n            border: 1px solid ${borderColor};\n            background: ${backGroundColor};`;

			assert
				.dom('[data-test-id="status"]')
				.hasAttribute(
					'style',
					expectedStyle,
					'Applies correct styles based on status color'
				);
		});

		test('it renders "Resolved" for resolution notes without status name', async function (assert) {
			// Mock model data for resolution note without status name
			this.set('model', {
				resolutionNote: true,
				status: {
					get(prop) {
						return prop === 'name' ? null : '#27313b';
					},
				},
			});

			// Render component
			await render(
				hbs`<AppComponents::StatusPage::Updates::Status @model={{this.model}} />`
			);

			// Verify status name shows "Resolved"
			assert
				.dom('[data-test-id="status"]')
				.hasText(this.intl.t('fs.common.resolved'), 'Displays "Resolved" for resolution notes without status name');
		});

		test('it renders "Completed" for maintenance resolution notes without status name', async function (assert) {
			// Mock model data for maintenance resolution note without status name
			this.set('model', {
				resolutionNote: true,
				status: {
					get(prop) {
						return prop === 'name' ? null : '#27313b';
					},
				},
			});

			// Render component with isMaintenanceUpdate prop
			await render(
				hbs`<AppComponents::StatusPage::Updates::Status @model={{this.model}} @isMaintenanceUpdate={{true}} />`
			);

			// Verify status name shows "Completed" for maintenance updates
			assert
				.dom('[data-test-id="status"]')
				.hasText(this.intl.t('fs.status_page.schedule_maintenance.status.completed'), 'Displays "Completed" for maintenance resolution notes without status name');
		});

		test('it renders "Update" as fallback when no status name is available', async function (assert) {
			// Mock model data without status name and not a resolution note
			this.set('model', {
				resolutionNote: false,
				status: {
					get(prop) {
						return prop === 'name' ? null : '#27313b';
					},
				},
			});

			// Render component
			await render(
				hbs`<AppComponents::StatusPage::Updates::Status @model={{this.model}} />`
			);

			// Verify status name shows "Update" as fallback
			assert
				.dom('[data-test-id="status"]')
				.hasText(this.intl.t('fs.common.update'), 'Displays "Update" as fallback when no status name is available');
		});
	}
);
