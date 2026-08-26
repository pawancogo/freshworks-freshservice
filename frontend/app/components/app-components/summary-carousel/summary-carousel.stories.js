import { hbs } from "ember-cli-htmlbars";
import { on } from "@ember/object/evented";

const createStoreMock = () => {
  return on("init", async function () {
    this.set("config", {
      moduleName: "change",
      detailsRoute: "changes.show",
      summaryComponent: "app-components/tcpr-common/summary-details/change",
      areFormFieldsRequired: true,
    });
  });
};

export default {
  title: "app-components/summary-carousel",
  component: "AppComponents::SummaryCarousel",
};

export const SummaryCarousel = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                    {{#if this.translationsLoaded}}
                        <AppComponents::SummaryCarousel
                          @items={{items}}
                          @config={{this.config}}
                          @toggleModal={{toggleModal}}
                          @currentPosition={{currentPosition}}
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

  name: "summary-carousel",

  argTypes: {
    items: {
      type: {
        name: "array",
        required: true,
      },

      description: "List of TCPR items",
    },

    config: {
      type: {
        name: "object",
        required: true,
      },

      control: {
        disable: true,
      },

      description:
        "Configuration for setting the detailsRoute and summary component",
    },

    toggleModal: {
      type: {
        name: "boolean",
        required: true,
      },

      description: "Toggle to show/hide the sidemodal",
    },

    currentPosition: {
      type: {
        name: "number",
      },

      description: "Used to represent the current index of the list of items",
    },
  },

  args: {
    items: [
      {
        id: 4,
        subject: "Test Subject",
        humanDisplayId: "CHN-4",
      },
      {
        id: 5,
        subject: "Test Subject1",
        humanDisplayId: "CHN-5",
      },
      {
        id: 6,
        subject: "Test Subject2",
        humanDisplayId: "CHN-6",
      },
    ],

    toggleModal: true,
    currentPosition: 0,
  },
};
