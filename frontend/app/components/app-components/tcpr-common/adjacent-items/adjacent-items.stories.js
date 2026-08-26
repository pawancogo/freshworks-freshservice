import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'app-components/tcpr-common/adjacent-items',
  component: 'AppComponentsTcprCommonAdjacentItems',
  parameters: {
    docs: {
      description: {
        component: "The AdjacentItems component provides navigation between adjacent items in a list, allowing users to move to the next or previous item. It supports features like tooltips, workspace applicability, and advanced filters."
      }
    },
  }
};

const mockCurrentAccount = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentAccount = context.lookup("service:current-account");

    setProperties(currentAccount, {
      id: 1,
    });
  });
};

const mockCurrentUser = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentUser = context.lookup("service:current-user");

    setProperties(currentUser, {
      userId: 1,
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <AppComponents::TcprCommon::AdjacentItems
            @model={{this.model}}
            @moduleConfig={{this.moduleConfig}}
            @navigateItem={{this.navigateItem}}
            @nextItemKey={{this.nextItemKey}}
            @prevItemKey={{this.prevItemKey}}
            @disableAdjItem={{this.disableAdjItem}}
          />
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockCurrentAccount: mockCurrentAccount(),
        mockCurrentUser: mockCurrentUser()
      },
    };
  },

  name: 'Default',

  argTypes: {
    model: {
      type: 'object',
      description: 'The model representing the current item.',
    },
    moduleConfig: {
      type: 'object',
      description: 'Configuration object for the module.',
    },
    navigateItem: {
      type: 'function',
      description: 'Callback function to navigate to a specific item.',
    },
    nextItemKey: {
      type: 'string',
      description: 'Translation key for the next item button tooltip.',
    },
    prevItemKey: {
      type: 'string',
      description: 'Translation key for the previous item button tooltip.',
    },
    disableAdjItem: {
      type: 'boolean',
      description: 'Flag to disable adjacent item navigation.',
    },
  },

  args: {
    model: EmberObject.create({
      displayId: 3,
      adjacentItems: () => Promise.resolve({ previous_item: 2, next_item: 4 }),
    }),
    moduleConfig: EmberObject.create({
      module: 'change',
      modulePlural: 'changes',
      viewIdKey: 'view',
      apiViewIdKey: 'filter',
      defaultView: 'my_open',
    }),
    navigateItem: (args) => action('navigateItem called with')(args),
    nextItemKey: 'fs.common.modules.quick_actions.adjacent_items.next_change',
    prevItemKey: 'fs.common.modules.quick_actions.adjacent_items.prev_change',
    disableAdjItem: false,
  },
};