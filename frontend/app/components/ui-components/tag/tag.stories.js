import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/tag',
	component: 'UiComponentsTag',
	parameters: {
		docs: {
			description: {
				component: 'Rectangle with text. Size & color variations available.'
			}
		}
	}
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
        <UiComponents::Tag
          @text="{{this.text}}"
				  @color="{{this.color}}"
				  @size="{{this.size}}"
        />
      `,
			context: {
				text: args.text,
				color: args.color,
				size: args.size
			},
			name: 'Orange, thin',
			argTypes: {
				text: {
					type: 'string',
					description: 'Text content of tag'
				},
				color: {
					type: 'string',
					description: '| orange |'
				},
				onDownvote: {
					type: 'string',
					description: '| thin |'
				}
			},

			args: {
				text: 'Orange thin',
				color: 'orange',
				size: 'thin'
			}
		};
	}
};
