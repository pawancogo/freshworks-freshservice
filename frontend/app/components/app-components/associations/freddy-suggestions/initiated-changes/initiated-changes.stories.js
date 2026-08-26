import { hbs } from "ember-cli-htmlbars";
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

const createStoreMock = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const store = context.lookup("service:store");
    const currentUser = context.lookup("service:current-user");
    const modelWithoutSuggestions = store.createRecord("ticket", {
      id: 1,
      subject: "Test Subject",
      human_display_id: "INC-1",
    });
    const modelWithSuggestions = store.createRecord("ticket", {
      id: 22,
      subject: "Test Subject",
      human_display_id: "INC-22",
    });
    const changeRecord = store.createRecord("change", {
      id: 4,
      subject: "Test Subject",
      priorityName: "Low",
      priority: 1,
      statusNameText: "Open",
      workspaceId: 30,
      humanDisplayId: "CHN-4",
    });
    const processedItemsMap = {
      change_cause: {
        collection: changeRecord,
        associated: true,
      },
    };
    this.setProperties({
      processedItemsMap,
      modelWithSuggestions,
      modelWithoutSuggestions,
    });

    setProperties(currentUser, {
      hasScopedAbilities: () => true,
    });
  });
};

export default {
  title: "app-components/associations/freddy-suggestions/initiated-changes",
  component: "AppComponents::Associations::FreddySuggestions::InitiatedChanges",
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
          {{#if this.translationsLoaded}}
					<AppComponents::Associations::FreddySuggestions::InitiatedChanges
						@model={{this.modelWithSuggestions}}
						@linkAssociateItem={{linkAssociateItem}}
						@moduleAssociationConfig={{this.moduleAssociationConfig}}
						@processedItemsData={{this.processedItemsMap}}
						@clearProcessedItemsMap={{clearProcessedItemsMap}}
					/>
          {{/if}}
        `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: "Default",

  argTypes: {
    model: {
      type: {
        name: "object",
        required: true,
      },

      control: {
        disable: true,
      },

      description: "Freddy Suggestion Model Instance",
    },

    linkAssociateItem: {
      description: "Parent Action to be triggered when entity is associated",

      type: {
        name: "method",
      },
    },

    moduleAssociationConfig: {
      type: {
        name: "object",
        required: true,
      },

      control: {
        disable: true,
      },

      description: "Configuration for associated module (change)",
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
    moduleAssociationConfig: {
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
  },
};

export const EmptySuggestions = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
          {{#if this.translationsLoaded}}
            <AppComponents::Associations::FreddySuggestions::InitiatedChanges
              @model={{this.modelWithoutSuggestions}}
			        @linkAssociateItem={{linkAssociateItem}}
				      @moduleAssociationConfig={{this.moduleAssociationConfig}}
				      @processedItemsData={{this.processedItemsMap}}
				      @clearProcessedItemsMap={{clearProcessedItemsMap}}
            />
          {{/if}}
        `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: "empty-suggestions",

  argTypes: {
    model: {
      type: {
        name: "object",
      },

      control: {
        disable: true,
      },

      description: "Freddy Suggestion Model Instance",
    },

    linkAssociateItem: {
      description: "Parent Action to be triggered when entity is associated",

      type: {
        name: "method",
      },
    },

    moduleAssociationConfig: {
      type: {
        name: "object",
      },

      control: {
        disable: true,
      },

      description: "Configuration for associated module",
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
    moduleAssociationConfig: {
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
  },
};
