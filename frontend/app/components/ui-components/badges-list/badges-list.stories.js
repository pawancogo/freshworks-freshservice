import { hbs } from 'ember-cli-htmlbars'; // always required
import {A} from '@ember/array'; // only required if an ember array is passed as argument to the component

export default {
  title: 'ui-components/badges-list',
  component: 'UiComponentsBadgesList',
  parameters: {
    docs: {
      description: {
        component: "The BadgesList component is used to display a list of badges, each with a type, label, visibility, and optional icon. It iterates over the provided badges array and renders each badge that is marked as visible."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded }}
                  <UiComponents::BadgesList
                      @badges={{this.badges}}
                  />
                {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    badges: {
      type: 'array',
      description: 'An array of badge objects, each containing type, label, visibility, and optional icon properties.',
    }
  },

  args: {
    badges: A([
      {
        labelKey: 'fs.common.archived',
        type: 'warning',
        visibility: true
      },
      {
        labelKey: 'fs.common.suppressed',
        type: 'grey-icon-fill',
        badgeClass: 'ml8',
        visibility: true,
        size: 'medium',
        icon: {
          name: 'stop-black',
        }
      }
    ])
  },
};