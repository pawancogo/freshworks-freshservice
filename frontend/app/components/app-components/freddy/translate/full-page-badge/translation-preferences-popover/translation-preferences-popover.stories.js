import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'app-components/freddy/translate/full-page-badge/translation-preferences-popover',
	component: 'FreddyTranslationPreferencesComponent',
};

const commonArgTypes = {
	isLanguageUndetected: { type: 'boolean' },
	fromLanguageDisplay: { type: 'string' },
	toLanguageDisplay: { type: 'string' },
	fromLanguageCode: { type: 'string' },
	detectedLanguageCode: { type: 'string' },
};

export const DetectedLanguage = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-language-panel-anchor"
					class="translation-toolbar-wrapper"
					style="padding: 24px;top: 50px;">
					<div class="translation-preferences-popover-content">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationPreferencesPopover
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@fromLanguageCode={{this.fromLanguageCode}}
						@detectedLanguageCode={{this.detectedLanguageCode}}
						@isLanguageUndetected={{this.isLanguageUndetected}}
						@onLanguageSelect={{this.onLanguageSelect}}
						@metricsPayload={{this.metricsPayload}} />
					</div>
				</div>
			`,
			context: {
				...args,
				onLanguageSelect: action('onLanguageSelect'),
				loadTranslation: loadTranslations(),
			},
		};
	},

	name: 'Detected language',
	argTypes: commonArgTypes,
	args: {
		isLanguageUndetected: false,
		fromLanguageDisplay: 'French',
		toLanguageDisplay: 'English',
		fromLanguageCode: 'fr',
		detectedLanguageCode: 'fr',
		metricsPayload: { moduleName: 'ticket', moduleId: 1 },
	},
};

export const AgentSelectedLanguage = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-language-panel-anchor"
					class="translation-toolbar-wrapper"
					style="padding: 24px;top: 50px;">
					<div class="translation-preferences-popover-content">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationPreferencesPopover
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@fromLanguageCode={{this.fromLanguageCode}}
						@detectedLanguageCode={{this.detectedLanguageCode}}
						@isLanguageUndetected={{this.isLanguageUndetected}}
						@onLanguageSelect={{this.onLanguageSelect}}
						@metricsPayload={{this.metricsPayload}} />
					</div>
				</div>
			`,
			context: {
				...args,
				onLanguageSelect: action('onLanguageSelect'),
				loadTranslation: loadTranslations(),
			},
		};
	},

	name: 'Agent selected language',
	argTypes: commonArgTypes,
	args: {
		isLanguageUndetected: false,
		fromLanguageDisplay: 'German',
		toLanguageDisplay: 'English',
		fromLanguageCode: 'de',
		detectedLanguageCode: 'fr',
		metricsPayload: { moduleName: 'ticket', moduleId: 1 },
	},
};

export const UndetectedLanguage = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-language-panel-anchor"
					class="translation-toolbar-wrapper"
					style="padding: 24px;top: 50px;">
					<div class="translation-preferences-popover-content">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationPreferencesPopover
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@fromLanguageCode={{this.fromLanguageCode}}
						@detectedLanguageCode={{this.detectedLanguageCode}}
						@isLanguageUndetected={{this.isLanguageUndetected}}
						@onLanguageSelect={{this.onLanguageSelect}}
						@metricsPayload={{this.metricsPayload}} />
					</div>
				</div>
			`,
			context: {
				...args,
				onLanguageSelect: action('onLanguageSelect'),
				loadTranslation: loadTranslations(),
			},
		};
	},

	name: 'Undetected language',
	argTypes: commonArgTypes,
	args: {
		isLanguageUndetected: true,
		fromLanguageDisplay: '--',
		toLanguageDisplay: 'English',
		fromLanguageCode: null,
		detectedLanguageCode: null,
		metricsPayload: { moduleName: 'ticket', moduleId: 1 },
	},
};
