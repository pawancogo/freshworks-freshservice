import { hbs } from 'ember-cli-htmlbars'; // always required
import { action } from '@storybook/addon-actions'; // only required if any callback function is passed as argument to the component

export default {
  title: 'ui-components/refresh-notification',
  component: 'UiComponentsRefreshNotification',
  parameters: {
    docs: {
      description: {
        component: "The Refresh Notification component is used to display a notification button that, when clicked, triggers a specified action. It is typically used to alert users to refresh a list or data set. The component conditionally renders based on the `showNotification` argument and supports custom content through block invocation."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
        <div style="margin-top:50px;">
          <UiComponents::RefreshNotification
            @showNotification={{this.showNotification}}
            @notificationButtonClicked={{this.notificationButtonClicked}}
          >
            {{#each this.notifications as |notification|}}
              {{#if notification.count}}
                <span class="notification-section">
                  <span class="notification-count">
                    {{notification.count}}
                  </span>
                  <span class="notification-label">
                    {{notification.label}}
                  </span>
                </span>
              {{/if}}
            {{/each}}
          </UiComponents::RefreshNotification>
        </div>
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
    showNotification: {
      type: 'boolean',
      description: 'Determines whether the notification button is displayed.',
    },
    notificationButtonClicked: {
      type: 'function',
      description: 'Callback function triggered when the notification button is clicked.',
    },
    notifications: {
      type: 'array',
      description: 'An array of notification objects to be displayed within the component.',
    }
  },

  args: {
    showNotification: true,
    notificationButtonClicked: () => action('Notification button clicked')(),
    notifications: [
      { count: 5, label: 'New Alerts' },
      { count: 2, label: 'Updates' }
    ]
  },
};