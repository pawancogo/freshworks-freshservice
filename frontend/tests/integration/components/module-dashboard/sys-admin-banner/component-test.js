import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { click, render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';

module(
	'Integration | Component | module-dashboard/sys-admin-banner',
	function (hooks) {
		// Arrange
		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser({sysAdminBanner: true});

			setProperties(this, {
				sinon: getSinonContext(),
				currentUser: this.owner.lookup('service:current-user'),
				currentAccount: this.owner.lookup('service:current-account'),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:current-user');
			this.owner.destroy('service:current-account');
		});

		test('it renders the sys-admin-banner', async function (assert) {
			// Act
			await render(hbs`<ModuleDashboard::SysAdminBanner />`);

			// Assert
			assert.dom('[data-test-id="sys-admin-banner"]').exists();

			assert
				.dom('.banner-title')
				.exists()
				.hasTagName('h4')
				.hasText(this.intl.t('fs.dashboard.banners.sys_admin.title'));

			assert
				.dom('.banner-desc')
				.exists()
				.hasTagName('p')
				.hasText(this.intl.t('fs.dashboard.banners.sys_admin.body'));

			assert
				.dom('#watch-video')
				.exists()
				.hasTagName('button')
				.hasAria(
					'label',
					this.intl.t('fs.dashboard.banners.sys_admin.heroes_in_action')
				)
				.hasText(this.intl.t('fs.dashboard.banners.sys_admin.heroes_in_action'));
		});

		test('it opens video', async function (assert) {
			// Act
			await render(hbs`<ModuleDashboard::SysAdminBanner />`);

			// Assert
			assert.dom('#watch-video').exists();

			// Act
			await click('#watch-video');
		});

		test('it closes the banner on click  of cross button', async function (assert) {
			// Act
			await render(hbs`<ModuleDashboard::SysAdminBanner />`);

			// Assert
			assert.dom('.close-btn').exists();

			// Act
			await click('.close-btn');
			await click('[data-test-id="modal-submit"]');

			assert.dom('[data-test-id="sys-admin-banner"]').doesNotExist();
		});
	}
);
