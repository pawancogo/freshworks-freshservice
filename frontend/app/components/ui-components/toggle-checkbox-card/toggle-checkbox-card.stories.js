import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/toggle-checkbox-card',
  component: 'UiComponentsToggleCheckboxCard',
  parameters: {
    docs: {
      description: {
        component: "The ToggleCheckboxCard component is a versatile UI component that combines a toggle switch with additional card information. It allows users to toggle a switch and provides options for label interaction and additional actions through yielded content."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::ToggleCheckboxCard
          @value={{this.value}}
          @disabled={{this.disabled}}
          @refreshToggle={{this.refreshToggle}}
          @info={{this.info}}
          @onToggleSwitch={{this.onToggleSwitch}}
          @labelRouteInfo={{this.labelRouteInfo}}
          @showBtnsOnHover={{this.showBtnsOnHover}}
        >
          <button
            type="button"
            data-test-id="template-edit-button"
            class="btn btn-icon"
            {{on "click" (fn this.triggerEdit this.template)}}
          >
            {{svg-jar "edit" }}
          </button>
          <button
            type="button"
            data-test-id="template-delete-button"
            class="btn btn-icon"
            {{on "click" (fn this.triggerDelete this.template)}}
          >
            {{svg-jar "delete" }}
          </button>
        </UiComponents::ToggleCheckboxCard>
      `,
      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    value: {
      type: 'boolean',
      description: 'The current state of the toggle switch.',
    },
    disabled: {
      type: 'boolean',
      description: 'Disables the toggle switch if set to true.',
    },
    refreshToggle: {
      type: 'boolean',
      description: 'Determines the visibility of toggle switch.',
    },
    info: {
      type: 'object',
      description: 'Contains label and subtext information for the card.',
    },
    onToggleSwitch: {
      type: 'function',
      description: 'Callback function triggered when the toggle switch is changed.',
    },
    labelRouteInfo: {
      type: 'object',
      description: 'Route information for the label link.',
    },
    showBtnsOnHover: {
      type: 'boolean',
      description: 'Shows additional buttons when hovering over the card.',
    },
    templateId: {
      type: 'string',
      description: 'The ID of the template for routing purposes.',
    },
    triggerDelete: {
      type: 'function',
      description: 'Function just used for demo purpose, not an actual argument to be passed.',
    },
    triggerEdit: {
      type: 'function',
      description: 'Function just used for demo purpose, not an actual argument to be passed.'
    },
  },

  args: {
    value: false,
    disabled: false,
    refreshToggle: false,
    info: { label: 'Sample Label', subText: 'Sample Subtext' },
    onToggleSwitch: () => action('Toggle switch changed')(),
    labelRouteInfo: { route: 'admin.document-templates.edit', model: 'sample-id' },
    showBtnsOnHover: true,
    templateId: 'sample-id',
    triggerDelete: () => action('Trigger delete')(),
    triggerEdit: () => action('Trigger edit')()
  },
};