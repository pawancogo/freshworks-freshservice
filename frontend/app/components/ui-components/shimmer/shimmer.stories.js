import { hbs } from "ember-cli-htmlbars";

export default {
  title: "ui-components/shimmer",
  component: "UiComponentsShimmerComponent",
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
            <UiComponents::Shimmer
              @count={{this.count}}
              @type={{this.type}}
            />
            `,

      context: {
        ...args,
      },
    };
  },

  name: "Default",

  argTypes: {
    count: {
      description: "Number of times shimmer lines/cards to be shown",

      type: {
        name: "number",
      },
    },

    type: {
      description: "Shimmer type you want to show",

      type: {
        name: "string",
      },
    },
  },

  args: {
    count: 10,
    type: "single-line",
  },
};

export const DetailsSidebarWidget = {
  ...Default,
  name: "details-sidebar-widget",
  args: {
    count: 1,
    type: "details-sidebar-widget",
  },
};
