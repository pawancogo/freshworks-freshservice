import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { module, test } from 'qunit';

const NAME = 'Firstname Lastname';
const EMAIL = 'firstname.lastname@freshworks.com';
const AVATAR = '/a/assets/images/venkat.jpg';

module(
	'Integration | Component | app-components/avatar-name-card',
	function (hooks) {
		setupRenderingTest(hooks);

		test('it renders a card, with name, email and avatar initial', async function (assert) {
			assert.expect(3);

			setProperties(this, { NAME, EMAIL, AVATAR });

			await render(
				hbs`<AppComponents::AvatarNameCard @name={{this.NAME}} @email={{this.EMAIL}} @avatarUrl={{this.AVATAR}} />`
			);

			const nameText = this.element.querySelector('.avatar-name').textContent;
			const emailText = this.element.querySelector('.avatar-email').textContent;
			const avatarElem = this.element.querySelector('.avatar__icon__img');

			assert.equal(nameText, NAME, 'Name is rendered in card');
			assert.equal(emailText, EMAIL, 'Email is rendered in card');
			assert.equal(avatarElem?.getAttribute('src'), AVATAR, 'Avatar image is set');
		});
	}
);
