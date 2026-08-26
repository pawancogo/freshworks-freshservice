import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { A } from '@ember/array';

export default {
  title: 'ui-components/bulk-actions/failed-items',
  component: 'UiComponentsBulkActionsFailedItems',
  parameters: {
    docs: {
      description: {
        component: "This component is used to display the failed items during bulk actions in a side modal. It provides detailed information about the failure reasons and allows users to navigate to the details page of each failed item."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <UiComponents::BulkActions::FailedItems
            @module={{this.module}}
            @bulkFailedItemsInfo={{this.bulkFailedItemsInfo}}
            @toggleModal={{this.toggleModal}}
            @bulkSelectedItems={{this.bulkSelectedItems}}
            @closeAction={{this.closeAction}}
          />
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Default',

  argTypes: {
    module: {
      type: 'string',
      description: 'Name of the ITIL module (e.g., ticket, problem, etc.).',
      control: false
    },
    bulkFailedItemsInfo: {
      type: 'array',
      description: 'Array of objects containing information about the failed items.',
    },
    toggleModal: {
      type: 'boolean',
      description: 'Boolean to toggle the visibility of the modal.',
    },
    bulkSelectedItems: {
      type: 'array',
      description: 'Array of selected items that failed during the bulk action.',
    },
    closeAction: {
      type: 'function',
      description: 'Function to execute when the modal is closed.',
    }
  },

  args: {
    module: 'change',
    bulkFailedItemsInfo: A([
      { code: 'violated_agent_groups_items', ids: [1, 2] },
      { code: 'workspace_configurations_violated', ids: [3, 4] }
    ]),
    toggleModal: true,
    bulkSelectedItems: A([
      EmberObject.create({ displayId: 1, subject: 'Change to update the router version', statusName: 'Open', humanDisplayId: 'CHN-1' }),
      EmberObject.create({ displayId: 2, subject: 'Change to upgrade the mac version', statusName: 'Closed', humanDisplayId: 'CHN-2' }),
      EmberObject.create({ displayId: 3, subject: 'Change to implement vpm', statusName: 'Closed', humanDisplayId: 'CHN-3' }),
      EmberObject.create({ displayId: 4, subject: 'Change to monitor swipe records', statusName: 'Closed', humanDisplayId: 'CHN-4' })
    ]),
    closeAction: () => action('Close modal')()
  },
};