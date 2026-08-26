import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
    component: 'UiComponentsEmberTableWrapperCommonCellComponentsDescriptionCell',
    parameters: {
        docs: {
            description: {
                component: 'Sample description for the component'
            }
        }
    }
}

export const Default = {
    render: (args) => {
        return {
            template: hbs`
                Your component invocation goes here, please refer to the simple button used here for example:
                <button type='button' class='btn btn-secondary' {{on 'click' this.callback}}>{{this.buttonLabel}}</button>
            `,
            context: {
                ...args,
                callback: () => action('button clicked')()
            },
        };
    },

    name: 'Default',

    argTypes: {
        buttonLabel: {
            description: 'Label for the button'
        }
        // your arg types goes here. controls table is constructed from this param.
    },

    args: {
        buttonLabel: 'Secondary Button'
        // your args goes here. There are the default values for the arg types.
    }
};

