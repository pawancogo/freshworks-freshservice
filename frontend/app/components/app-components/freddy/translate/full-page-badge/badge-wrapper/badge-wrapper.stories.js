import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'app-components/freddy/translate/full-page-badge/badge-wrapper',
	component: 'FreddyTranslateBadgeWrapperComponent',
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
				<div class="full-page-translate-badge" style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::BadgeWrapper
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@fromLanguageCode={{this.fromLanguageCode}}
						@detectedLanguageCode={{this.detectedLanguageCode}}
						@isLanguageUndetected={{this.isLanguageUndetected}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@onLanguageSelect={{this.onLanguageSelect}}
						@metricsPayload={{this.metricsPayload}} />
				</div>
			`,
			context: {
				...args,
				toggleLiveTranslate: action('toggleLiveTranslate'),
				onLanguageSelect: action('onLanguageSelect')
			},
		};
	},

	name: 'Default',

	argTypes: {
		isTranslationInProgress: { type: 'boolean' },
		hasTranslationError: { type: 'boolean' },
		canRetry: { type: 'boolean' },
		hasAgentUpdatedLanguage: { type: 'boolean' },
		liveTranslateOn: { type: 'boolean' },
		isLanguageUndetected: { type: 'boolean' },
		translateBtnText: { type: 'string' },
		fromLanguageDisplay: { type: 'string' },
		toLanguageDisplay: { type: 'string' },
		fromLanguageCode: { type: 'string' },
		detectedLanguageCode: { type: 'string' },
	},

	args: {
		isTranslationInProgress: false,
		hasTranslationError: false,
		canRetry: false,
		hasAgentUpdatedLanguage: false,
		liveTranslateOn: false,
		isLanguageUndetected: false,
		translateBtnText: 'Translate',
		fromLanguageDisplay: 'Spanish',
		toLanguageDisplay: 'English',
		fromLanguageCode: 'es',
		detectedLanguageCode: 'es',
		metricsPayload: { moduleName: 'ticket', moduleId: 1 },
	},
};

export const LiveTranslateOn = {
	render: (args) => {
		return {
			template: hbs`
				<div class="full-page-translate-badge" style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::BadgeWrapper
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@fromLanguageCode={{this.fromLanguageCode}}
						@detectedLanguageCode={{this.detectedLanguageCode}}
						@isLanguageUndetected={{this.isLanguageUndetected}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@onLanguageSelect={{this.onLanguageSelect}}
						@metricsPayload={{this.metricsPayload}} />
				</div>
			`,
			context: {
				...args,
				toggleLiveTranslate: action('toggleLiveTranslate'),
				onLanguageSelect: action('onLanguageSelect')
			},
		};
	},

	name: 'Live translate on',

	argTypes: Default.argTypes,

	args: {
		...Default.args,
		liveTranslateOn: true,
		translateBtnText: 'Show original',
		hasAgentUpdatedLanguage: false
	},
};
