import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import hbs from 'htmlbars-inline-precompile';
import sams from 'freshservice/mirage/fixtures/sams';

import licensesTab from 'freshservice/tests/pages/components/module-sam/sam-licenses';

// Freshservice details from sams fixture is used here
let FRESHSERVICE = sams.find((app) => app.id === 2);
let FIRST_LICENSE_NAME = 'Amazon License';
let LAST_LICENSE_NAME = 'Zoom License';

module('Integration | Component | module-sam | details | licenses', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		let store = this.owner.lookup('service:store');
		let storeRecord = store.createRecord('sam', FRESHSERVICE);
		let model = {
			sam: storeRecord
		};

		this.set('model', model);
	});

	test('add contract button should be shown only if user has manageContracts permission', async function(assert) {

		// Arrange-Only view_ci, no manage_contract permission
		let curUser = {
			privileges: ['view_ci']
		};

		stubCurrentUser(curUser);

		// Act
		await render(hbs`<ModuleSam::Details::Licenses
			@model = {{model}}
		/>`);

		assert.notOk(licensesTab.isAddLicenseVisible);
	});

	test('clicking on the name header should sort the table based on license name', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationLicenses');

		// Act
		await render(hbs`<ModuleSam::Details::Licenses
			@model = {{model}}
		/>`);

		await licensesTab.sortByName();
		// Assert - name sorted in desc order
		assert.equal(licensesTab.tableRows.objectAt(0).name, LAST_LICENSE_NAME);

		await licensesTab.sortByName();
		// Assert - aname sorted in asc order
		assert.equal(licensesTab.tableRows.objectAt(0).name, FIRST_LICENSE_NAME);

	});

	test('next and prev button in the pagination should render respective pages', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationLicenses');

		// Act
		await render(hbs`<ModuleSam::Details::Licenses
			@model = {{model}}
		/>`);

		await licensesTab.navigateToNext();
		// Assert
		assert.equal(licensesTab.pageInfo, this.intl.t('fs.common.paginate_showing_x_to_y_of_z', {"end":22,"start":21,"total":22}));

		await licensesTab.navigateToPrev();

		// Assert
		assert.equal(licensesTab.pageInfo, this.intl.t('fs.common.paginate_showing_x_to_y_of_z', {"end":20,"start":1,"total":22}));

	});

});
