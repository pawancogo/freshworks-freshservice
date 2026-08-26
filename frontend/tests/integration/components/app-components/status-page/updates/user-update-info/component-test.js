import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';

import UserUpdateInfo from 'freshservice/tests/pages/components/app-components/status-page/updates/user-update-info';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	getStatusUpdateData
} from 'freshservice/tests/integration/helpers/status-page/incident';
import {
	getUpdateUserInfo
} from 'freshservice/tests/integration/helpers/status-page/update';

const userUpdateInfo = create(UserUpdateInfo);

module('Integration | Component | app-components/status-page/updates/user-update-info', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	async function setComponentArgs(statusUpdate, userMR){
		this.momentService = this.owner.lookup('service:moment');
		const agentsGroups = this.owner.lookup('service:agents-groups');

		await agentsGroups.taskInstance;

		const updateMR = this.server.schema.statusUpdates.find(statusUpdate.id);

		setProperties(this, {
			model: statusUpdate,
			size: 'small',
			userMR,
			updateMR
		});
	}


	async function renderComponent() {
		await render(hbs`
			<AppComponents::StatusPage::Updates::UserUpdateInfo
				@model={{this.model}}
				@size={{this.size}}
			/>
		`);
	}

  test('it renders', async function(assert) {
		const { statusUpdate, userMR } = await getStatusUpdateData(this);

		await setComponentArgs.call(this, statusUpdate, userMR);

		await renderComponent();

		assert.ok(userUpdateInfo.avatar.classNames.includes('avatar__icon--small'), 'Passed avatar size is rendered');
		assert.equal(userUpdateInfo.details.text, getUpdateUserInfo(this.updateMR, this.userMR), 'Updated by user info is rendered');
  });

	test('it renders forgotten user update info', async function (assert) {
		const { statusUpdate, userMR } = await getStatusUpdateData(this, true);

		await setComponentArgs.call(this, statusUpdate, userMR);

		await renderComponent();

		assert.equal(userUpdateInfo.details.text, getUpdateUserInfo(this.updateMR, this.userMR, true), 'Updated by forgotten user info is rendered');
	});
});
