import sinon from 'sinon';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';

import planningFieldsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';

module('Integration | Component | app-components/tcpr-common/planning-fields-list/planning-field/actions', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	this.renderComponent = async () => {
		await render(hbs `
			<AppComponents::TcprCommon::PlanningFieldsList::PlanningField::Actions
				@model            = {{this.model}}
				@deleteAction     = {{this.deletePlanningFieldCallback}}
				@openFieldEditor  = {{this.openFieldEditor}}
				@field            = {{this.field}}
			/>
		`);
	};

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.module = MODULE_CONFIG.module;
		// problem cause
		this.field = MODULE_PLANNING_FIELDS[this.module][0];
		this.openFieldEditor = sinon.spy();
	});

	hooks.afterEach(async function() {
		this.store.unloadAll(MODULE_CONFIG.module);
		this.owner.destroy('service:store');
	});

	test('Should be able to delete planning field', async function(assert) {
		this.deletePlanningFieldCallback = sinon.spy();

		await this.renderComponent();

		await planningFieldsPage.actionButtons.triggerDeleteAction();
		assert.dom('.ember-modal-dialog .ember-modal-header .title').hasText(this.intl.t('fs.common.delete_confirmation', { module: this.intl.t(this.field.title) }), 'Confirmation modal should have proper title');
		await planningFieldsPage.confirmSubmit();
		assert.ok(this.deletePlanningFieldCallback.calledOnce, 'Successfully called delete callback');
	});

	test('Should not be able to delete planning field if user clicks on modal cancel', async function(assert) {
		this.deletePlanningFieldCallback = sinon.spy();

		await this.renderComponent();

		await planningFieldsPage.actionButtons.triggerDeleteAction();
		assert.dom('.ember-modal-dialog').exists(null, 'Should show the modal upon clicking the delete button');
		await planningFieldsPage.confirmCancel();
		assert.notOk(this.deletePlanningFieldCallback.calledOnce, 'Cancelled delete action');
	});
});
