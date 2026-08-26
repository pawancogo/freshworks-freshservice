import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { A } from '@ember/array';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'ui-components/common-module/view-actions',
  component: 'UiComponentsCommonModuleViewActions',
  parameters: {
    docs: {
      description: {
        component: "This component provides actions for managing views in a module, including creating, updating, and deleting views. It supports multi-workspace mode and handles permissions for view actions."
      }
    },
  }
};

const mockAgentGroups = () => {
  return on("init", async function () {
    const context = getOwner(this);
    context.lookup('service:agents-groups');
  });
};

const mockCurrentUser = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentUser = context.lookup('service:current-user');

    setProperties(currentUser, {
      hasAbility: () => true,
      hasAbilities: () => true,
      hasScopedAbilities: () => true,
      userId: 1,
      isAdmin: true,
      groups: A([1, 2, 3])
    });
  });
};

const mockStore = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    const record = store.createRecord('ticket-filter', {
      id: '1',
      name: 'Sample View',
      queryHash: [],
      advancedQueryHash: {
        'all': [{
          'condition': 'workspace_id',
          'operator': 'is',
          'value': 1
        }]
      },
      default: false,
      editable: true,
    });

    record.save({ adapterOptions: { modelParams: {} } });
    this.selectedView = store.peekRecord('ticket-filter', '1');
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <div id="ember-testing">
            <UiComponents::AppToaster/>
            <div class="view-wrapper" id="header-page-title-container">
              <span class="view-module">Tickets List</span>
              <span class="view-selected">{{this.selectedView.name}}</span>
              <UiComponents::CommonModule::ViewActions
                @config={{this.config}}
                @callback={{this.callback}}
                @modelParams={{this.modelParams}}
                @selectedView={{this.selectedView}}
                @skipWorkspaceCheck={{this.skipWorkspaceCheck}}
                @saveSkippedViews={{this.saveSkippedViews}}
                @moduleViews={{this.moduleViews}}
                @updateViews={{this.updateViews}}
                @updateEditableViews={{this.updateEditableViews}}
                @resetViewQueryParams={{this.resetViewQueryParams}}
                @workspaceId={{this.workspaceId}}
                @customWsFilter={{this.customWsFilter}}
                @workspaceChoices={{this.workspaceChoices}}
              />
            </div>
          </div>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockCurrentUser: mockCurrentUser(),
        mockStore: mockStore(),
        mockAgentGroups: mockAgentGroups()
      },
    };
  },

  name: 'Default',

  argTypes: {
    config: {
      type: 'object',
      description: 'Configuration object for the view actions component',
    },
    callback: {
      type: 'function',
      description: 'Callback function to handle view actions',
    },
    modelParams: {
      type: 'object',
      description: 'Parameters for the model associated with the view',
      control: false
    },
    selectedView: {
      type: 'object',
      description: 'The currently selected view',
      control: false
    },
    skipWorkspaceCheck: {
      type: 'boolean',
      description: 'Flag to skip workspace check',
      control: false
    },
    saveSkippedViews: {
      type: 'array',
      description: 'List of views to skip saving',
      control: false
    },
    moduleViews: {
      type: 'array',
      description: 'List of module views',
      control: false
    },
    updateViews: {
      type: 'function',
      description: 'Function to update views',
    },
    updateEditableViews: {
      type: 'function',
      description: 'Function to update editable views',
    },
    resetViewQueryParams: {
      type: 'function',
      description: 'Function to reset view query parameters',
    },
    workspaceId: {
      type: 'string',
      control: false,
      description: 'ID of the workspace',
    },
    customWsFilter: {
      type: 'object',
      description: 'Custom workspace filter',
      control: false
    },
    workspaceChoices: {
      type: 'array',
      description: 'Choices for workspace selection',
      control: false
    }
  },

  args: {
    config: EmberObject.create({
      module: 'alert',
      moduleViewModel: 'ticket-filter',
      viewActions: {
        permissions: {
          canCreateAndUpdateView: true,
          canManageView: true
        }
      }
    }),
    callback: action('Callback function was called'),
    modelParams: EmberObject.create({
      order_by: 'name',
      order_type: 'asc'
    }),
    skipWorkspaceCheck: false,
    saveSkippedViews: A(['archived']),
    moduleViews: A(),
    updateViews: action('Update views function was called'),
    updateEditableViews: action('Update editable views function was called'),
    resetViewQueryParams: action('Reset view query parameters function was called'),
    workspaceId: '1',
    customWsFilter: EmberObject.create({
      condition: 'workspace_id',
      operator: 'is',
      value: [1]
    }),
    workspaceChoices: A([{ id: 1, name: 'Workspace 1' }, { id: 2, name: 'Workspace 2' }])
  },
};