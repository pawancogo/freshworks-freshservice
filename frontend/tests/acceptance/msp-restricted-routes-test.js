import { module, test } from 'qunit';
import { setupApplicationTest } from "ember-qunit";
import { visit, currentURL } from '@ember/test-helpers';
import { tick } from 'freshservice/tests/lib/utils';

module('Acceptance | MSP Restricted Routes Test', function (hooks) {
	setupApplicationTest(hooks);

	test('MSP_ENV: visiting /admin/data-archival transitions to dashboard', async function (assert) {
		await visit('/admin/data-archival');
		await tick(1000);
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/msteams transitions to dashboard', async function (assert) {
		await visit('/admin/msteams');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/msteams/install transitions to dashboard', async function (assert) {
		await visit('/admin/msteams/install');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/msteams/settings transitions to dashboard', async function (assert) {
		await visit('/admin/msteams/settings');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/slack transitions to dashboard', async function (assert) {
		await visit('/admin/slack');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/slack/install transitions to dashboard', async function (assert) {
		await visit('/admin/slack/install');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/custom_objects transitions to dashboard', async function (assert) {
		await visit('/admin/custom_objects');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('MSP_ENV: visiting /admin/collaborate transitions to dashboard', async function (assert) {
		await visit('/admin/collaborate');
		assert.equal(currentURL(), '/dashboard/default');
	});
});
