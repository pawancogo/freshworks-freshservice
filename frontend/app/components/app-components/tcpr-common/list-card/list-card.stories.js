import { hbs } from "ember-cli-htmlbars";
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";

const createStoreMock = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const store = context.lookup("service:store");
    const cardRecord = store.createRecord("change", {
      id: 4,
      subject: "Test Subject",
      priorityName: "Low",
      priority: 1,
      statusNameText: "Open",
      workspaceId: 30,
      humanDisplayId: "CHN-4",
    });
    this.set("cardRecord", cardRecord);
  });
};

export default {
  title: "app-components/tcpr-common/list-card",
  component: "AppComponents::TcprCommon::ListCard",
};

export const ListCard = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                    {{#if this.translationsLoaded}}
                        <AppComponents::TcprCommon::ListCard
                            @cardItem={{this.cardRecord}}
                            @moduleName={{this.moduleName}}
                            @parentPath={{this.parentPath}}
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

  name: "list-card",

  argTypes: {
    cardItem: {
      type: {
        name: "object",
      },

      control: {
        disable: true,
      },

      description: "Object of the entity to be displayed in the card",
    },

    moduleName: {
      type: {
        name: "string",
      },

      description: "Module to be displayed on card",
    },

    parentPath: {
      type: {
        name: "string",
      },

      description: "Path to redirect the object to",
    },
  },

  args: {
    moduleName: "change",
    parentPath: "/a/changes",
  },
};
