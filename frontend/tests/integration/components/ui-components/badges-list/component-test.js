import { hbs } from 'ember-cli-htmlbars';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import BadgesLists from 'freshservice/tests/pages/components/ui-components/badges-list';

module('Integration | Components | Ui-components | ember-badge', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('should correctly render single badge with icon', async function (assert) {
		this.set('badgesList', [
			{ badgeClass: 'ember-badge-success', labelKey: 'fs.common.archived', visibility: true, icon: { name: 'announcement' } },
		]);
		await render(hbs`<UiComponents::BadgesList @badges={{this.badgesList}}/>`);

		assert.equal(BadgesLists.badges.length, 1, 'There should be only one badges');
		assert.ok(BadgesLists.badges.objectAt(0).icon.isPresent, 'The first badge should have an icon');
	});

	test('should correctly render multiple badges', async function (assert) {
		this.set('badgesList', [
			{ type: 'success', size:'medium', labelKey: 'fs.common.archived', visibility: true, icon: { name: 'announcement' } },
			{ type: 'warning', labelKey: 'fs.common.archived', visibility: false },
			{ type: 'error', labelKey: 'fs.common.archived', visibility: true, icon: { name: 'cross', class: 'error-icon' } },
			{ type: 'info', labelKey: 'fs.common.archived', visibility: true },
		]);
		await render(hbs`<UiComponents::BadgesList @badges={{this.badgesList}}/>`);

		assert.equal(BadgesLists.badges.length, 3, 'There should be 3 badges');
		assert.equal(BadgesLists.badges.objectAt(0).text, t('fs.common.archived'), 'The first badge should have the label "Success Badge"');
		assert.ok(BadgesLists.badges.objectAt(0).isVisible, 'The first badge should be visible');
		assert.ok(BadgesLists.badges.objectAt(0).icon.isPresent, 'The first badge should have an icon with ember-svg class');
		assert.ok(BadgesLists.badges.objectAt(1).icon.isPresent, 'The second badge should have an icon with ember-svg class');
		assert.notOk(BadgesLists.badges.objectAt(2).icon.isPresent, 'The third badge should not have an icon');
	});
});
