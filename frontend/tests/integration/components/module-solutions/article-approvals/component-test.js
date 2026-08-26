import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import Solutions from 'freshservice/tests/pages/components/module-solutions/common';

module('Integration | Component | module-solutions/article-approvals', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('articles');
		this.server.loadFixtures('approvals');
		this.server.loadFixtures('users');

		this.owner.lookup('router:main').setupRouter();

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render article approvals and successfully approve article', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const articles = await this.store.query('article', { filter: 'assigned_approvals', page: 1 });

		setProperties(this, {
			model: articles,
			onPageChange: () => {}
		});

		await render(hbs`<ModuleSolutions::ArticleApprovals @articles={{model}} @class="awaiting-approvals" @onPageChange={{action onPageChange}} />`);

		// each article should contain 1 approval
		assert.equal(Solutions.approvals.assignedCount, articles.length);

		await Solutions.approvals.list.objectAt(1).approve();
		assert.ok(successFlash.calledOnce);
	});

	test('Should throw error for already approved approval', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { filter: 'assigned_approvals', page: 1 });

		setProperties(this, {
			model: articles,
			onPageChange: () => {}
		});

		await render(hbs`<ModuleSolutions::ArticleApprovals @articles={{model}} @class="awaiting-approvals" @onPageChange={{action onPageChange}} />`);

		await Solutions.approvals.list.objectAt(0).approve();
		assert.ok(dangerFlash.calledOnce);
	});
});
