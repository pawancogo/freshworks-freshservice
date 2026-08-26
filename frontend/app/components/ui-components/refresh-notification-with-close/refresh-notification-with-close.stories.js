import { hbs } from 'ember-cli-htmlbars'; // always required
import { action } from '@storybook/addon-actions'; // only required if any callback function is passed as argument to the component
import { A } from '@ember/array'; // only required if an ember array is passed as argument to the component

export default {
  title: 'ui-components/refresh-notification-with-close',
  component: 'UiComponentsRefreshNotificationWithClose',
  parameters: {
    docs: {
      description: {
        component: "The RefreshNotificationWithClose component is designed to display a notification with a refresh button and a close button. It is used to alert users about updates and allows them to refresh the content or dismiss the notification."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::RefreshNotificationWithClose
          @showNotification={{this.showNotification}}
          @notificationButtonClicked={{this.notificationButtonClicked}}
          @hideNotification={{this.hideNotification}}
          @count={{this.count}}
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
        </UiComponents::RefreshNotificationWithClose>
      `,
      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    showNotification: {
      type: 'boolean',
      description: 'Determines if the notification should be shown.',
    },
    notificationButtonClicked: {
      type: 'function',
      description: 'Callback function triggered when the refresh button is clicked.',
    },
    hideNotification: {
      type: 'function',
      description: 'Callback function triggered to hide the notification.',
    },
    count: {
      type: 'object',
      description: 'Object containing the count of updates and conversations.',
    },
    notifications: {
      type: 'array',
      description: 'Array of notification objects to be displayed.',
    },
  },

  args: {
    showNotification: true,
    notificationButtonClicked: () => action('Notification button clicked')(),
    hideNotification: () => action('Hide notification')(),
    count: { updates: 5, conversations: 2 },
    notifications: A([
      { count: 1, label: 'New update available' },
      { count: 2, label: 'New conversations' }
    ]),
  },
};