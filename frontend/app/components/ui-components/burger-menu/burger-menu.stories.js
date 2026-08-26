import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';
import { set } from '@ember/object';

export default {
  title: 'ui-components/burger-menu',
  component: 'UiComponentsBurgerMenu',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <div id='header-page-title-container'>
                    <UiComponents::BurgerMenu
                        @triggerText = {{this.triggerText}}
                        @triggerTextId = {{this.triggerTextId}}
                        @customClass = {{this.customClass}}
                        @closeCallback = {{this.closeCallback}}
                        @hideBurgerIcon = {{this.hideBurgerIcon}}
                        @noMenu = {{this.noMenu}}>
                        {{#each this.items as |item| }}
                            <div role='menuitem' class='menuitem {{if item.selected 'active'}}' {{on 'click' (fn this.onClick item this)}} >
                                {{item.label}}
                            </div>
                        {{/each}}
                    </UiComponents::BurgerMenu>
                </div>
            `,

      context: {
        ...args,

        items: [
          {
            selected: true,
            label: 'Menu A',
          },
          {
            selected: false,
            label: 'Menu B',
          },
          {
            selected: false,
            label: 'Menu C',
          },
        ],

        closeCallback: () => action('menu close callback trigerred')(),

        onClick: function (item, context) {
          context.items.forEach((menu) => {
            set(menu, 'selected', false);
          });

          set(item, 'selected', true);
          action(`${item.label} was clicked`)();
        },
      },
    };
  },

  name: 'Default',

  argTypes: {
    triggerTextId: {
      description: 'Trigger elements ID',

      type: {
        name: 'string',
        required: false,
      },

      control: false,
    },

    triggerText: {
      description: 'Text displayed near the burger menu icon',

      type: {
        name: 'string',
        required: true,
      },
    },

    hideBurgerIcon: {
      description: 'Decides whether the burger icon should be shown',

      type: {
        name: 'boolean',
        required: false,
      },
    },

    renderInBody: {
      description:
        "Decides whether the element should be rendered inside body or head ( basically adds 'page-heading' class to the menu if false)",

      type: {
        name: 'boolean',
        required: false,
      },

      control: false,
    },

    customClass: {
      description: 'Adds a custom class',

      type: {
        name: 'string',
        required: false,
      },

      control: false,
    },
  },

  args: {
    triggerText: 'Custom menu',
    hideBurgerIcon: false,
    customClass: 'custom-class',
    renderInBody: true,
    triggerTextId: '',
  },
};
