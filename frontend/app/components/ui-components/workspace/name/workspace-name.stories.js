import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";

export default {
  title: 'ui-components/workspace/name',
  component: 'UiComponentsWorkspaceName',
  parameters: {
    docs: {
      description: {
        component: "The WorkspaceName component is designed to display the name of a workspace. It can be used to show the name of the workspace in case of inactive workspaces it appends (Deactivated) to the name. The component is styled to fit within the UI components library, ensuring consistency across the application."
      }
    },
  }
};

const createStoreMock = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    const activeWorkspace = store.createRecord('workspace', {
      id: 76,
      name: 'SPS Info World',
      state: 'active',
    });
    const inactiveWorkspace = store.createRecord('workspace', {
      id: 75,
      name: 'MGM International',
      state: 'inactive',
    });
    this.set('activeWorkspace', activeWorkspace);
    this.set('inactiveWorkspace', inactiveWorkspace);
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
            {{#if this.translationsLoaded}}
            <div>
                <h1>Active Workspace:</h1>
                <UiComponents::Workspace::Name @workspace={{this.activeWorkspace}} />
            </div>
            <br />
            <div>
                <h4>Inactive Workspace:</h4>
                <UiComponents::Workspace::Name @workspace={{this.inactiveWorkspace}} />
            </div>
            {{/if}}
            `, 

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    workspace: {
      description: 'Workspace object whose name is to be displayed.',

      type: 'workspace',
    },
  },

  args: {
  },
};
