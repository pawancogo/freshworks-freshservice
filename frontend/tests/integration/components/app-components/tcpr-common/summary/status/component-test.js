import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';

module(
	'Integration | Component | app-components | tcpr-common | summary | status',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(function () {
			this.setProperties({
				model: {
					summaryStatus: { name: 'Open' },
					currentStatus: 'open',
					workspace: { name: 'Workspace 1' },
				},
				module: 'ticket',
				modelType: 'tickets',
				hideDueBy: false,
				showPriority: true,
				editPermission: true,
				isFormFieldsLoading: false,
				calculateDateMenuPosition: sinon.spy(),
				currentAccount: {
					isMultiWorkspaceMode: true,
					isProblemSlaPolicyEnabled: true,
				},
			});
		});

		test('it renders', async function (assert) {
			await render(hbs`
				<AppComponents::TcprCommon::Summary::Status
					@model={{this.model}}
					@modelType={{this.modelType}}
					@hideDueBy={{this.hideDueBy}}
					@showPriority={{this.showPriority}}
					@editPermission={{this.editPermission}}
					@isFormFieldsLoading={{this.isFormFieldsLoading}}
					@calculateDateMenuPosition={{this.calculateDateMenuPosition}}
				/>
    `);

			assert.dom('.status-info').exists();
			assert.dom('.status-field').hasText('Open');
		});

		test('it shows workspace details if multi-workspace mode is enabled', async function (assert) {
			await render(hbs`
				<AppComponents::TcprCommon::Summary::Status
					@model={{this.model}}
					@modelType={{this.modelType}}
					@hideDueBy={{this.hideDueBy}}
					@showPriority={{this.showPriority}}
					@editPermission={{this.editPermission}}
					@isFormFieldsLoading={{this.isFormFieldsLoading}}
					@calculateDateMenuPosition={{this.calculateDateMenuPosition}}
				/>
    `);

			assert.dom('.workspace-label-info').exists();
			assert.dom('.ws-name').hasText('Workspace 1');
		});

		test('MSP_ENV: it does not shows workspace details', async function (assert) {
			await render(hbs`
				<AppComponents::TcprCommon::Summary::Status
					@model={{this.model}}
					@modelType={{this.modelType}}
					@module={{this.module}}
					@hideDueBy={{this.hideDueBy}}
					@showPriority={{this.showPriority}}
					@editPermission={{this.editPermission}}
					@isFormFieldsLoading={{this.isFormFieldsLoading}}
					@calculateDateMenuPosition={{this.calculateDateMenuPosition}}
				/>
    `);

			assert.dom('.workspace-label-info').doesNotExist();
		});
	}
);
