import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/app-install-page',
  component: 'UiComponentsAppInstallPage',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
                <div class='servicebot-app'>
                  <UiComponents::AppInstallPage
                    @app = {{this.app}}
                    @onInstallHandler = {{this.onInstallHandler}}
                  />
                </div>
              {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        onInstallHandler: () => action('install button clicked')(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    app: {
      description:
        'App details. Mandatory properties - icon, title, description, overview(overview tab component path), howToInstall(howToInstall tab component path). Optional Properties - badge, badgeClass, screenshots',

      type: 'object',
    },

    onInstallHandler: {
      description: 'Install button callback on click',

      type: 'function',
    },

    installLabel: {
      description:
        "Install button label. This is optional if not provided default 'Install' text will be used",

      type: 'string',
    },
  },

  args: {
    app: {
      icon: 'slack',
      title: 'Slack',
      description: 'Slack description',
      badge: 'Beta',
      badgeClass: 'ember-badge-warning',
      overview: 'admin/servicebot/msteams/overview',
      howToInstall: 'admin/servicebot/msteams/how-to-install',

      screenshots: [
        {
          url: '/a/assets/images/msteams-screenshots/get-instant-help.svg',
          altText: 'get instant help',
        },
      ],
    },
  },
};

export const WithoutEmberBadgeAndScreenshots = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
                <div class='servicebot-app'>
                  <UiComponents::AppInstallPage
                    @app = {{this.app}}
                    @onInstallHandler = {{this.onInstallHandler}}
                  />
                </div>
              {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        onInstallHandler: () => action('install button clicked')(),
      },
    };
  },

  name: 'Without ember badge and screenshots',

  args: {
    app: {
      icon: 'slack',
      title: 'Slack',
      description: 'Slack description',
      overview: 'admin/servicebot/msteams/overview',
      howToInstall: 'admin/servicebot/msteams/how-to-install',
    },
  },
};

export const WithDifferentInstallButtonLabel = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
              <div class='servicebot-app'>
                <UiComponents::AppInstallPage
                  @app = {{this.app}}
                  @onInstallHandler = {{this.onInstallHandler}}
                  @installLabel = {{this.installLabel}}
                />
              </div>
              {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        onInstallHandler: () => action('install button clicked')(),
      },
    };
  },

  name: 'With different install button label',

  args: {
    app: {
      icon: 'slack',
      title: 'Slack',
      description: 'Slack description',
      overview: 'admin/servicebot/msteams/overview',
      howToInstall: 'admin/servicebot/msteams/how-to-install',
    },

    installLabel: 'fs.common.enable_link_text',
  },
};

export const AppInProgressWithDefaultInProgressMessage = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
              <div class='servicebot-app'>
                <UiComponents::AppInstallPage
                  @app = {{this.app}}
                  @onInstallHandler = {{this.onInstallHandler}}
                  @installLabel = {{this.installLabel}}
                />
              </div>
              {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        onInstallHandler: () => action('install button clicked')(),
      },
    };
  },

  name: 'App in-progress with default in-progress message',

  args: {
    app: {
      icon: 'slack',
      title: 'Slack',
      description: 'Slack description',
      overview: 'admin/servicebot/msteams/overview',
      howToInstall: 'admin/servicebot/msteams/how-to-install',
      isInProgress: true,
    },

    installLabel: 'fs.common.enable_link_text',
  },
};

export const AppInProgressWithCustomInProgressMessage = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
              <div class='servicebot-app'>
                <UiComponents::AppInstallPage
                  @app = {{this.app}}
                  @onInstallHandler = {{this.onInstallHandler}}
                  @installLabel = {{this.installLabel}}
                />
              </div>
              {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        onInstallHandler: () => action('install button clicked')(),
      },
    };
  },

  name: 'App in-progress with custom in-progress message',

  args: {
    app: {
      icon: 'slack',
      title: 'Slack',
      description: 'Slack description',
      overview: 'admin/servicebot/msteams/overview',
      howToInstall: 'admin/servicebot/msteams/how-to-install',
      isInProgress: true,
      inProgressMessage: 'Please wait, updates in progress',
    },

    installLabel: 'fs.common.enable_link_text',
  },
};
