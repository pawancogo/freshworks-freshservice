import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";

export default {
  title: 'app-components/tcpr-common/quick-update',
  component: 'AppComponentsTcprCommonQuickUpdate',
  parameters: {
    docs: {
      description: {
        component: "The Quick Update component provides a dropdown interface for updating planning fields associated with a module. It dynamically adjusts visibility and interactivity based on the current state of the fields and the module type."
      }
    },
  }
};

const mockStore = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    store.createRecord('change-planning-field', {
      id: 1
    });
  });
};

const mockModuleFieldService = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const moduleFields = context.lookup('service:module-fields');
    moduleFields.fetchModuleFields.perform('release');
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <div class="tcpr-show-page">
            <div class="tcpr-summary-and-actions">
              <div class="quick-actions-bar">
                <div class="right-bar" style="width: 100%">
                  <AppComponents::TcprCommon::QuickUpdate
                    @isPlanningFieldsLoading={{this.isPlanningFieldsLoading}}
                    @isSolutionLoading={{this.isSolutionLoading}}
                    @model={{this.model}}
                    @module={{this.module}}
                    @switchTab={{this.switchTab}}
                  />
                </div>
              </div>
            </div>
          </div>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockStore: mockStore(),
        mockModuleFieldService: mockModuleFieldService()
      },
    };
  },

  name: 'Default',

  argTypes: {
    isPlanningFieldsLoading: {
      type: 'boolean',
      description: 'Indicates if the planning fields are currently loading.'
    },
    isSolutionLoading: {
      type: 'boolean',
      description: 'Indicates if the solution is currently loading.'
    },
    model: {
      type: 'object',
      description: 'The model object associated with the quick update.'
    },
    module: {
      type: 'string',
      description: 'The module name for which the quick update is being performed.',
      control: { disable: true }
    },
    switchTab: {
      type: 'function',
      description: 'Callback function to switch tabs.'
    }
  },

  args: {
    isPlanningFieldsLoading: false,
    isSolutionLoading: false,
    model: EmberObject.create({
      id: 1,
      closeBtnDisabled: false
    }),
    module: 'release',
    switchTab: action('Switch tab was called with args')
  },
};