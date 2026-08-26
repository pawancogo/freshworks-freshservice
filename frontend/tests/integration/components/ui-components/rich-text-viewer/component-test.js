import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import RichTextViewerObj from 'freshservice/tests/pages/components/ui-components/rich-text-viewer';
import { LIGHT_THEME_CONTENT, EXPECTED_DARK_THEME_CONTENT } from 'freshservice/tests/constants/rich-text-editor';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

module('Integration | Component | ui-components/rich-text-viewer', function(hooks) {
  setupRenderingTest(hooks);

	function getThemePreferenceObject(theme){
		return {
			userData: {
				preferences: {
					theme_preference: theme
				}
			}
		}
	}

	async function renderComponent(){
		await render(hbs`
<UiComponents::RichTextViewer @content={{this.content}}/>
		`);
	}

	hooks.beforeEach(function(){
		this.content = LIGHT_THEME_CONTENT;
	});

  test('it renders rich text in light theme', async function(assert) {
		await renderComponent.call(this);

		assert.equal(RichTextViewerObj.content, LIGHT_THEME_CONTENT,
			'Light theme content is rendered if there is no preference set');

		/**
		 * Setting currentTheme's "selectedTheme" instead of currentUser's "preferences.theme_preference"
		 * because currentTheme's "selectedTheme" is set on service initialization and on theme change
		 */
		const currentTheme = this.owner.lookup('service:current-theme');
		currentTheme.selectedTheme = 'light';

		await renderComponent.call(this);

		assert.equal(RichTextViewerObj.content, LIGHT_THEME_CONTENT,
			'Light theme content is rendered if preference is set to light');

		// TODO:ITOM: Add Assertions for System Theme
  });

	test('it renders rich text in dark theme', async function(assert) {
		stubCurrentUser(getThemePreferenceObject('dark'));

		await renderComponent.call(this);

		assert.equal(RichTextViewerObj.content, EXPECTED_DARK_THEME_CONTENT,
			'Dark theme content is rendered if preference is set to dark');

		// TODO:ITOM: Add Assertions for System Theme
	});

	test('it renders on switching theme', async function(assert) {
		await renderComponent.call(this);

		// Switching to dark theme
		const currentUser = this.owner.lookup('service:current-user');
		currentUser.userData = getThemePreferenceObject('dark').userData;
		var themePreferenceUpdatedEvent = new CustomEvent('FS::ThemePreferenceUpdated', { detail: { themePreference: 'dark' } });
		document.dispatchEvent(themePreferenceUpdatedEvent);

		await settled();

		assert.equal(RichTextViewerObj.content, EXPECTED_DARK_THEME_CONTENT,
			'Dark theme content is rendered when preference is changed to dark');
	});

	test('it renders rich text when contentAlreadyThemed argument is true', async function (assert) {
		await renderComponent.call(this);
		assert.equal(RichTextViewerObj.content, LIGHT_THEME_CONTENT,
			'Passed content is rendered when contentAlreadyThemed argument is true');
	});
});
