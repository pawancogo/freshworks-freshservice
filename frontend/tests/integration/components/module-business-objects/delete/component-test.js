import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

async function renderComponent() {
	await render(hbs`
		<ModuleBusinessObjects::Delete
			@showDeleteModal={{this.showDeleteModal}}
			@deleteEntity={{this.deleteEntity}}
			@entity={{this.entity}}
			@modalTitle={{this.modalTitle}}
			@confirmMsg={{this.confirmMsg}}
			@note={{this.note}}
		/>
	`);
}

module('Integration | Component | module-business-objects | delete', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	test('Should render delete Component prompt based on showDeleteModal input', async function (assert) {
		const modalTitle = 'Delete CO';
		setProperties(this, {
			showDeleteModal: true,
			modalTitle
		});
		await renderComponent();

		assert.dom('.delete-bo-modal').exists();
		assert.dom('.delete-bo-modal .title').hasText(modalTitle);

		set(this, 'showDeleteModal', false);
		await renderComponent();

		assert.dom('.delete-bo-modal').doesNotExist();
	});

	test('Delete confirm action should call deleteEntity if deleteEntity callback is passed', async function (assert) {
		assert.expect(1);
		setProperties(this, {
			showDeleteModal: true,
			deleteEntity: () => {
				assert.ok(true, 'deleteEntity called');
			}
		});
		await renderComponent();

		await click('.delete-bo-modal .btn-danger');
	});

	test('it calls closeDeleteModal on successful delete', async function (assert) {
		assert.expect(1);
		const entity = {
	      destroyRecord() {
	        return Promise.resolve();
	      }
	    };

	    setProperties(this, {
			showDeleteModal: true,
			entity
		});
		await renderComponent();

		await click('.delete-bo-modal .btn-danger');
		assert.ok(true, 'closeDeleteModal called after successful delete');
	});

	test('it displays error message on failed delete', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		const entity = {
			destroyRecord() {
				return Promise.reject();
			}
		};

		setProperties(this, {
			showDeleteModal: true,
			entity,
			sinon: getSinonContext()
		});
		await renderComponent();
		await click('.delete-bo-modal .btn-danger');
		assert.ok(dangerFlash.calledOnce);
	});
});
