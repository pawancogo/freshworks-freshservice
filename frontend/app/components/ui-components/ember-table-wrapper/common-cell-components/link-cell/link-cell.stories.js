import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/ember-table-wrapper/common-cell-components/link-cell',
	component: 'UiComponentsEmberTableWrapperCommonCellComponentsLinkCell',
	parameters: {
		docs: {
			description: {
				component: 'A cell component that renders a link based on the provided value. It can be used in an Ember Table to display clickable links.',
			}
		}
	}
};

export const Default = {
		render: (args) => {
			return {
				template: hbs`
					<UiComponents::EmberTableWrapper::CommonCellComponents::LinkCell @value="{{this.value}}" />
	  		`,
				context: {
					value: args.value
				},
			name: 'Default',
			argTypes: {
				value: {
					type: 'string',
					description: 'URL to be displayed as a link'
				},
			},

			args: {
				value: 'link-to-somewhere',
			}
		};
	}
};
