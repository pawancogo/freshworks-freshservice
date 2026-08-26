import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';

export default {
	title: 'app-components/status-page/notify-subscribers-toggle',
	component: 'AppComponents::StatusPage::NotifySubscribersToggle',
	parameters: {
		docs: {
			description: {
				component:
					'Toggle to control email notification via notify_channels. ' +
					'Derives a boolean state from the notify_channels array ([1] = on, [] = off). ' +
					'When @disabled is true, the switch is non-interactive and a tooltip explains why.',
			},
		},
		layout: 'padded',
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<div style="max-width: 480px; border: 1px solid #e5e7eb; border-radius: 8px; padding: 16px;">
						<AppComponents::StatusPage::NotifySubscribersToggle
							@model={{this.model}}
							@label={{this.label}}
							@description={{this.description}}
						/>
					</div>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Default (enabled)',

	argTypes: {
		model: {
			control: 'object',
			description: 'Model with a notify_channels array attr. [1] = notify on, [] = notify off.',
		},
		label: {
			control: 'text',
			description: 'Toggle label shown as the title.',
		},
		description: {
			control: 'text',
			description: 'Sub-title shown below the label.',
		},
	},

	args: {
		model: EmberObject.create({ notify_channels: [1] }),
		label: 'Notify subscribers',
		description: 'Send email notifications to all subscribers when this status page is updated.',
	},
};

export const ToggledOff = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<div style="max-width: 480px; border: 1px solid #e5e7eb; border-radius: 8px; padding: 16px;">
						<AppComponents::StatusPage::NotifySubscribersToggle
							@model={{this.model}}
							@label={{this.label}}
							@description={{this.description}}
						/>
					</div>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Toggled off',

	args: {
		model: EmberObject.create({ notify_channels: [] }),
		label: 'Notify subscribers',
		description: 'Send email notifications to all subscribers when this status page is updated.',
	},
};

export const Disabled = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<div style="max-width: 480px; border: 1px solid #e5e7eb; border-radius: 8px; padding: 16px;">
						<AppComponents::StatusPage::NotifySubscribersToggle
							@model={{this.model}}
							@label={{this.label}}
							@description={{this.description}}
							@disabled={{true}}
						/>
					</div>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Disabled (with tooltip)',

	args: {
		model: EmberObject.create({ notify_channels: [1] }),
		label: 'Notify subscribers',
		description: 'Notifications are disabled for private status pages without internal user restriction.',
	},
};

export const CustomClass = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<div style="max-width: 480px;">
						<AppComponents::StatusPage::NotifySubscribersToggle
							@model={{this.model}}
							@label={{this.label}}
							@description={{this.description}}
							@customClass={{this.customClass}}
						/>
					</div>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Custom class',

	args: {
		model: EmberObject.create({ notify_channels: [1] }),
		label: 'Notify subscribers',
		description: 'An optional customClass is applied to the root wrapper element.',
		customClass: 'mt16',
	},
};
