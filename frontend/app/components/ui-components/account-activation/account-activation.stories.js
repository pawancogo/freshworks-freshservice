import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'ui-components/account-activation',
  component: 'UiComponentsAccountActivation',
  parameters: {
    docs: {
      description: {
        component: "The Account Activation component is responsible for checking if the current user has an active Fresh ID. If the user has an active Fresh ID, it yields the content; otherwise, it displays a page error with a specific image and translated text for the title and description."
      }
    },
  }
};

const mockCurrentUser = (hasActiveFreshId) => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentUser = context.lookup("service:current-user");

    setProperties(currentUser, {
      hasActiveFreshId: hasActiveFreshId,
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <UiComponents::AccountActivation>
            Sample page content
          </UiComponents::AccountActivation>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockCurrentUser: mockCurrentUser(args.hasActiveFreshId),
      },
    };
  },

  name: 'Default',

  argTypes: {
    hasActiveFreshId: {
      type: 'boolean',
      description: 'Indicates if the current user has an active Fresh ID. (This data is internally computed by the component from currentUser service)',
    },
  },

  args: {
    hasActiveFreshId: false
  },
};