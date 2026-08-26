import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';
import DocumentationTemplate from './documentation-template.mdx';
import '!style-loader!css-loader!sass-loader!./assets/storybook.scss';
import { THEMES } from './constants/themes';

export const parameters = {
	controls: {
		matchers: {
			color: /(background|color)$/i,
			date: /Date$/,
		},
	},
	docs: {
		page: DocumentationTemplate,
		source: { 
			// This will auto generate the sample invocation for the component in the documentation from the written story
			transform : (src) => {
			  let regexToFindTemplate = /`([^`]*)`/g
			  let template = src.match(regexToFindTemplate)?.[0] || src;
			  // Find the number of leading spaces on the first line
			  let indentationCount = template.match(/^\s+/gm)?.[0]?.length;

			  if (indentationCount) {
				// Create a regex to match the specified number of leading spaces
				let removeIndentationRegex = new RegExp(`^\\s{0,${indentationCount}}`, 'gm');
				// Remove the leading spaces from each line
				template = template.replace(removeIndentationRegex, '');
			  }

			  return template.replace(/`/g, '');
			}
		}
	},
	options: {
		storySort: {
			method: 'alphabetical' // sorting stories alphabetically
		}
	}
}

// automatic document generation
export const tags = ['autodocs'];

// The properties under this can be globally accessed by all stories
export const initialGlobals = {
	// Loading translations for stories - default to english for now
	loadTranslations() {
		return on('init', function () {
			this._super(...arguments);
			let intlService = getOwner(this)
				.lookup('service:intl');

			if (intlService.locales.length) return;

			fetch('/a/translations/en.json?skipMirage').then(response => {
				response.json().then(translations => {
					intlService.addTranslations('en', translations);
					intlService.setLocale('en');
					this.set('translationsLoaded', true);
				});
			});
		});
	}
};

export const globalTypes = {
	theme: {
		name: 'Theme',
		description: 'Switch theme for components',
		defaultValue: 'light',
		toolbar: {
			items: [{ value: 'light', title: 'Light', icon: 'sun' }, { value: 'dark', title: 'Dark', icon: 'moon' }],
			dynamicTitle: true,
		},
	},
};

/**
 * Switch the theme between light and dark
 */
export const decorators = [
	(Story, context) => {
		const theme = context.globals.theme || 'light';
		addThemeToStory(theme);
		return Story();
	},
];

const addThemeToStory = (theme) => {
	Object.keys(THEMES).forEach((themeKey) => {
		if (themeKey == theme) {
			document.documentElement.classList.add(THEMES[themeKey]);
		} else {
			document.documentElement.classList.remove(THEMES[themeKey]);
		}
	});
	if (window?.USER_ATTRIBUTES?.agent?.preferences) {
		window.USER_ATTRIBUTES.agent.preferences.theme_preference = theme;
	}
	const themePreferenceUpdatedEvent = new CustomEvent(
		'FS::ThemePreferenceUpdated',
		{
			detail: { themePreference: theme },
		}
	);
	document.dispatchEvent(themePreferenceUpdatedEvent);
};
