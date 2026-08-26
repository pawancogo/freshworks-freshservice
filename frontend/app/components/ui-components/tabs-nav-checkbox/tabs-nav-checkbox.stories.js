import { hbs } from "ember-cli-htmlbars";

export default {
  title: "ui-components/tabs-nav-checkbox",
  component: "UiComponentsTabsNavCheckboxComponent",
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
            <UiComponents::TabsNavCheckbox
              @paneId={{this.paneId}}
              @activeId={{this.activeId}}
              @item={{this.item}}
            />
            `,

      context: {
        ...args,
      },
    };
  },

  name: "Default",

  argTypes: {
    paneId: {
      description: "Id of the tab",

      type: {
        name: "string",
      },
    },

    activeId: {
      description: "Id of the active tab",

      type: {
        name: "string",
      },
    },

    item: {
      description: "Tab item properties",

      type: {
        name: "object",
      },
    },
  },

  args: {
    paneId: 'first_tab',
    activeId: 'first_tab',
    item: {
      elementId: 'first_tab',
      label: 'First Tab',
      title: 'First Tab',
      tabNavImgUrl: '',
      isActive: true,
      callbackFn: () => {},
    }
  },
};
