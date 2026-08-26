// This is a sample file used for Storybook CSF file generation using AI
import { hbs } from 'ember-cli-htmlbars'; // always required
import { action } from '@storybook/addon-actions'; // only required if any callback function is passed as argument to the component
import EmberObject from '@ember/object'; // only required if any model is passed as argument to the component
import {A} from '@ember/array'; // only required if an ember array is passed as argument to the component
import { getOwner } from "@ember/application"; // only required if currentUser/currentAccount/mockStore  or any other service mocks are included
import { on } from "@ember/object/evented"; // only required if currentUser/currentAccount/mockStore  or any other service mocks are included
import { setProperties } from "@ember/object"; // only required if currentUser/currentAccount/mockStore  or any other service mocks are included

export default {
  title: 'ui-components/sample-component',
  component: 'UiComponentsSampleComponent',
  parameters: {
    docs: {
      description: {
        component: "Sample description"
      }
    },
  }
};

// only needed if component uses currentUser service, similar approach can be used for mocking other services if needed
const mockCurrentUser = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentUser = context.lookup("service:current-user");

    setProperties(currentUser, {
      // similar to below, mock the methods that are used in the component from currentUser service
      hasAbility: () => true,
      hasAbilities: () => true,
      hasScopedAbilities: () => true,
    });
  });
};

// only needed if component uses currentAccount service, similar approach can be used for mocking other services if needed
const mockCurrentAccount = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentAccount = context.lookup("service:current-account");

    setProperties(currentAccount, {
      // similar to below, mock the methods that are used in the component from currentAccount service
      hasAllFeatures: () => true,
      hasTempFeature: () => true,
      hasFeature: () => true,
      hasAnyFeature : () => true
    });
  });
};

// only needed if component.js uses store.peekRecord
const mockStore = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    store.createRecord('model-name', { // replace model-name with the actual model name
      id: 1
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded }}
                  {{! Apptoaster is required only if the component.js file uses flashMessages }}
                  <UiComponents::AppToaster/>
                  <UiComponents::SampleComponent
                      @objectArgument={{this.objectArgument}}
                      @stringArgument={{this.stringArgument}}
                      @dropdownArgument={{this.dropdownArgument}}
                      @callback={{this.callback}}
                  />
                {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockCurrentAccount: mockCurrentAccount(),
        mockCurrentUser: mockCurrentUser(),
        mockStore: mockStore()
      },
    };
  },

  name: 'Default',

  argTypes: {
    objectArgument: {
      type: 'object',
      description: 'This is a sample object argument',
    },
    stringArgument: {
      type: 'string',
      description: 'This is a sample string argument',
    },
    modelArgument: {
      type: 'object',
      description: 'This is a sample model argument',
    },
    dropdownArgument: {
      type: 'select',
      options: ['option1', 'option2'],
      description: 'This is a sample dropdown argument'
    },
    callback: {
      type: 'function',
      description: 'This is a sample callback function',
    },
    emnerArrayArgument: {
      type: 'array',
      description: 'This is a sample ember array argument'
    }
  },

  args: {
    objectArgument: {
        // required attributes to be added here
    },
    stringArgument: 'sample string',
    modelArgument: EmberObject.create(),
    dropdownArgument : 'option1',
    callback: () => action('Callback function was called')(),
    emberArrayArgument: A()
  },
};
