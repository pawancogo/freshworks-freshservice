import { hbs } from 'ember-cli-htmlbars';
import './placeholders.stories.css';

export default {
	title: 'Components/App Components/Placeholders',
	component: 'AppComponents::Placeholders',
	argTypes: {
		modules: { control: 'array' },
		dynamicPlaceholders: { control: 'object' },
		purpose: { control: 'text' },
		showBtnLabel: { control: 'text' },
		hideBtnLabel: { control: 'text' },
	},
	parameters: {
		docs: {
			story: {
				inline: true,
				height: '400px',
			},
		},
	},
};

const Template = (args) => ({
	template: hbs`
	<div class="storybook-placeholder-wrapper">
		<label for="subject">{{t "fs.common.subject"}}</label><br>
		<input type="text" id="subject" class="placeholder-target" placeholder={{t "fs.common.placeholder.click_here"}}><br>
		<label for="description">{{t "fs.common.description"}}</label><br>
		<textarea id="description" class="placeholder-target" placeholder={{t "fs.common.placeholder.accepts_placeholders"}}></textarea>
		<br>
		<AppComponents::Placeholders @modules={{this.modules}} @dynamicPlaceholders={{this.dynamicPlaceholders}} @purpose={{this.purpose}} @showBtnLabel={{this.showBtnLabel}} @hideBtnLabel={{this.hideBtnLabel}} />
	</div>
  `,
	context: args,
});

export const Default = Template.bind({});
Default.args = {
	modules: ['ticket'],
	dynamicPlaceholders: {
		ticket: () => ({
			name: 'ticket',
			label: 'Ticket Placeholders',
			placeholders: [
				{
					name: 'ticket_id',
					label: 'Ticket ID',
					value: '{{ticket.id}}',
				},
				{
					name: 'ticket_subject',
					label: 'Ticket Subject',
					value: '{{ticket.subject}}',
				},
			],
		}),
	},
	purpose: 'storybook-placeholders-',
	showBtnLabel: 'Insert Placeholder',
	hideBtnLabel: 'Close Placeholders',
};

export const WithGroupedPlaceholders = Template.bind({});
WithGroupedPlaceholders.args = {
	modules: ['ticket'],
	dynamicPlaceholders: {
		ticket: () => ({
			name: 'basic_ticket',
			label: 'Basic Ticket Placeholders',
			type: 'group',
			placeholders: [
				{
					name: 'ticket_id',
					label: 'Ticket ID',
					value: '{{ticket.id}}',
				},
				{
					name: 'ticket_subject',
					label: 'Ticket Subject',
					value: '{{ticket.subject}}',
				},
			],
		}),
	},
};

export const WithDependentPlaceholders = Template.bind({});
WithDependentPlaceholders.args = {
	modules: ['ticket', 'requester', 'dependent'],
	dynamicPlaceholders: {
		dependent: [
			{
				name: 'Dependent Field',
				placeholders: [
					{
						label: 'Dynamic Placeholder 1',
						value: '{{dependent.dynamic_1}}',
					},
					{
						label: 'Dynamic Placeholder 2',
						value: '{{dependent.dynamic_2}}',
					},
				],
			},
		],
	},
	purpose: 'storybook-placeholders-dependent-',
	showBtnLabel: 'Insert Placeholder',
	hideBtnLabel: 'Close Placeholders',
};
