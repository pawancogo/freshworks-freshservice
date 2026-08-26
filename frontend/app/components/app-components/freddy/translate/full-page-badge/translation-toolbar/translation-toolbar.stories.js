import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'app-components/freddy/translate/full-page-badge/translation-toolbar',
	component: 'AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar',
};

const commonArgTypes = {
	asTrigger: { type: 'boolean' },
	isTranslationInProgress: { type: 'boolean' },
	hasTranslationError: { type: 'boolean' },
	canRetry: { type: 'boolean' },
	hasAgentUpdatedLanguage: { type: 'boolean' },
	liveTranslateOn: { type: 'boolean' },
	translateBtnText: { type: 'string' },
	fromLanguageDisplay: { type: 'string' },
	toLanguageDisplay: { type: 'string' },
};

const defaultArgs = {
	asTrigger: false,
	isTranslationInProgress: false,
	hasTranslationError: false,
	canRetry: false,
	hasAgentUpdatedLanguage: false,
	liveTranslateOn: false,
	translateBtnText: 'Translate',
	fromLanguageDisplay: 'Spanish',
	toLanguageDisplay: 'English',
};

const buildContext = (args, loadTranslations) => ({
	...args,
	toggleLiveTranslate: action('toggleLiveTranslate'),
	onEditOpen: action('onEditOpen'),
	loadTranslation: loadTranslations(),
});

export const DetectedLanguage = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Detected language',
	argTypes: commonArgTypes,
	args: { ...defaultArgs },
};

export const LiveTranslateOn = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Live translate on',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		liveTranslateOn: true,
		translateBtnText: 'Show original',
	},
};

export const AgentUpdatedLanguage = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Agent updated language',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		hasAgentUpdatedLanguage: true,
		fromLanguageDisplay: 'French',
		toLanguageDisplay: 'English',
	},
};

export const Translating = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Translating',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		isTranslationInProgress: true,
	},
};

export const ErrorWithRetry = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Error with retry',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		hasTranslationError: true,
		canRetry: true,
	},
};

export const ErrorWithoutRetry = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Error without retry',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		hasTranslationError: true,
		canRetry: false,
	},
};

export const Trigger = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div
					id="translation-toolbar-wrapper"
					class="translation-toolbar-wrapper"
					style="padding: 24px;">
					<AppComponents::Freddy::Translate::FullPageBadge::TranslationToolbar
						@asTrigger={{this.asTrigger}}
						@isTranslationInProgress={{this.isTranslationInProgress}}
						@hasTranslationError={{this.hasTranslationError}}
						@canRetry={{this.canRetry}}
						@hasAgentUpdatedLanguage={{this.hasAgentUpdatedLanguage}}
						@liveTranslateOn={{this.liveTranslateOn}}
						@translateBtnText={{this.translateBtnText}}
						@fromLanguageDisplay={{this.fromLanguageDisplay}}
						@toLanguageDisplay={{this.toLanguageDisplay}}
						@toggleLiveTranslate={{this.toggleLiveTranslate}}
						@onEditOpen={{this.onEditOpen}} />
				</div>
			`,
			context: buildContext(args, loadTranslations),
		};
	},

	name: 'Trigger (collapsed)',
	argTypes: commonArgTypes,
	args: {
		...defaultArgs,
		asTrigger: true,
	},
};
