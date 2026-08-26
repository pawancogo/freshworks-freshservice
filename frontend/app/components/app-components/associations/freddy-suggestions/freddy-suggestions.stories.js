import { hbs } from "ember-cli-htmlbars";
import { on } from "@ember/object/evented";
import { getOwner } from "@ember/application";
import { setProperties } from "@ember/object";

const createStoreMock = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const store = context.lookup("service:store");
    const currentAccount = context.lookup("service:current-account");
    const currentUser = context.lookup("service:current-user");
    const workspace = context.lookup("service:workspaces");
    const model = store.createRecord("ticket", {
      id: 22,
      subject: "Test Subject",
      human_display_id: "INC-22",
    });
    this.set("model", model);
    setProperties(currentAccount, {
      hasFreddyConfig: () => true,
      hasTempFeature: () => true,
      hasFeature: () => true,
    });
    setProperties(currentUser, {
      hasScopedAbilities: () => true,
    });
    Object.defineProperty(workspace, "getWorkspaceObjectById", {
      get() {
        return () => {
          return {
            id: 30,
            name: "Sample IT workspace",
            template_type: "IT",
          };
        };
      },
    });
  });
};

export default {
  title: "app-components/associations/freddy-suggestions",
  component: "AppComponents::Associations::FreddySuggestions",
};

export const FreddySuggestions = {
  render: (args) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}
          <AppComponents::Associations::FreddySuggestions
            @moduleName={{this.moduleName}}
            @model={{this.model}}
            @linkAssociateItem={{linkAssociateItem}}
            @associationConfig={{this.associationConfig}}
            @processedItemsMap={{this.processedItemsMap}}
            @clearProcessedItemsMap={{clearProcessedItemsMap}}
          />
        {{/if}}
        `,

      context: {
        ...args,
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: "freddy-suggestions",

  argTypes: {
    model: {
      type: {
        name: "object",
        required: true,
      },

      control: {
        disable: true,
      },

      description: "Model (TCPR) instance for Freddy Suggestions",
    },

    moduleName: {
      type: {
        name: "string",
        required: true,
      },

      description: "Freddy suggestions are enabled for this module (ticket).",
    },

    linkAssociateItem: {
      description: "Parent Action to be triggered when entity is associated",

      type: {
        name: "method",
      },
    },

    associationConfig: {
      type: {
        name: "array",
        required: true,
      },

      control: {
        disable: true,
      },

      description: "Configuration for Associated Cards (TCPR Modules)",
    },

    processedItemsMap: {
      type: {
        name: "object",
      },

      description:
        "Add/Update processedItemsMap when entity is associated or de-associated",
    },

    clearProcessedItemsMap: {
      description:
        "Action triggered to clear the associated/de-associated properties from the processedItemsMap",

      type: {
        name: "method",
      },
    },
  },

  args: {
    moduleName: "ticket",
    processedItemsMap: {},

    associationConfig: [
      {
        cardTitle: "fs.common.modules.associations.change_initiating_ticket",
        cardTitleMultiple:
          "fs.common.modules.associations.changes_initiating_ticket",

        createConfig: {
          body: {
            change_type: "change_cause",
          },
        },

        eventType: "changeAssociated",
        modalTitle: "Associate a change",
        moduleName: "ticket",
        subModuleName: "change",
        subModuleType: "change_cause",
      },
    ],
  },
};
