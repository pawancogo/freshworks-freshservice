import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import addForm from 'freshservice/tests/pages/components/module-sam/form';
import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import sams from 'freshservice/mirage/fixtures/sams';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

import {
	currentURL
} from '@ember/test-helpers';

const STATUSDD = {
	managed: 2,
	ignored: 1,
	restricted: 0
};

const TYPEDD = {
	saas: 0,
	desktop: 1,
	mobile: 2
};

const SOFTWAREPROPS = {
	name: 'Google chrome',
	status: 'managed',
	type: 'SaaS',
	notes: 'Latest version',
	publisher: 'Freshworks'
};
const ADRESS_BOOK_MANAGER = sams.find((app) => app.id === 1);

// module('Acceptance | Component | module-sam | list | add-new', function(hooks) {
module('Acceptance | Component | module-sam | list | add-new', function(hooks) {
	setupApplicationTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	test('Adding a new software should take us to details page and display the properties in properties tab', async function(assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: "Enterprise"
			},
			isSingleWsMode: true
		});
		stubCurrentUser({
			...PLAY_GOD_USER,
			userData: {
				privileged_workspaces: {
					manage_ci: [8]
				}
			}
		});
		this.store = this.owner.lookup('service:store');
		await this.store.findAll('workspace');
		this.server.create('sam', ADRESS_BOOK_MANAGER);
		this.server.loadFixtures('applicationFields');

		// Act - navigating to all filer due to the existing console error in absence of filter
		await samList.visitAll();
		await addForm.triggerAdd()
			.fillName(SOFTWAREPROPS.name)
			.fillNotes(SOFTWAREPROPS.notes);
		await addForm.formUtils.selectSingle('applicationType', TYPEDD.saas);
		await addForm.formUtils.selectSingle('status', STATUSDD.managed);
		await addForm.formUtils.autocompleteSelectMultiple('manufacturer', SOFTWAREPROPS.publisher, 1);
		await addForm.submitForm();
		// Assert
		assert.equal(currentURL(), '/applications/1');
		assert.equal(samDetails.nameText, SOFTWAREPROPS.name);
		assert.equal(samDetails.statusText, SOFTWAREPROPS.status);
		assert.equal(samDetails.typeText, this.intl.t('fs.common.saas'));
		assert.equal(samDetails.notesText, SOFTWAREPROPS.notes);
		assert.equal(samDetails.manufacturerText, SOFTWAREPROPS.publisher);
	});

});
