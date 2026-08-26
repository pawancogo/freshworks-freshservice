import { hbs } from "ember-cli-htmlbars";
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";

const createStoreMock = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const store = context.lookup("service:store");
    store.createRecord("service", { id: 1, name: "Service1" });
    store.createRecord("service", { id: 2, name: "Service2" });
    const model = store.createRecord("change", {
      id: 4,
      subject: "Test Subject",
      priorityName: "Low",
      priority: 1,
      status: 1,
      statusNameText: "Open",
      workspaceId: 30,
      humanDisplayId: "CHN-4",
    });
    this.set("model", model);
  });
};

export default {
  title: "app-components/tcpr-common/summary-details/change",
  component: "AppComponentsTcprCommonSummaryDetailsChange",
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded}}
                    <AppComponents::TcprCommon::SummaryDetails::Change
                        @model={{this.model}}
                        @options={{options}}
                        @setLoading={{setLoading}}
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

      description: "Change Model",
    },

    options: {
      type: {
        name: "object",
        required: true,
      },

      control: {
        disable: true,
      },

      description: "Configuration for having form fields",
    },

    setLoading: {
      type: {
        name: "function",
      },

      description: "Will call the function whenever loading happens",
    },
  },

  args: {
    options: {
      formFields: [
        {
          name: "status",
          label: "Status",
        },
        {
          name: "priority",
          label: "Priority",
        },
        {
          name: "agent",
          label: "Agent",
        },
        {
          name: "change_type",
          label: "Change Type",
        },
        {
          name: "impact",
          label: "Impact",
        },
        {
          name: "risk",
          label: "Risk",
        },
      ],
    },

    setLoading: () => {},
  },
};
