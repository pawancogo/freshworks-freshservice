import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'app-components/tcpr-common/advanced-time-entries',
  component: 'AppComponentsTcprCommonAdvancedTimeEntries',
  parameters: {
    docs: {
      description: {
        component: "The Advanced Time Entries component is designed to manage and display time entries within a specified module. It integrates with React components to render time entry widgets and provides functionality to handle permissions and loading states."
      }
    },
  }
};

const mockMspTimeEntries = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const mspTimeEntries = context.lookup("service:msp.time-entries");

    setProperties(mspTimeEntries, {
      getTimeEntryPermissions: () => ({ show: true, edit: true, disableActions: false })
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <AppComponents::TcprCommon::AdvancedTimeEntries
            @permissions={{this.permissions}}
            @model={{this.model}}
            @module={{this.module}}
          />
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockMspTimeEntries: mockMspTimeEntries(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    permissions: {
      type: 'object',
      description: 'Permissions object to control the visibility and editability of time entries.',
    },
    model: {
      type: 'object',
      description: 'The model object containing data related to the time entries.',
    },
    module: {
      type: 'string',
      description: 'The module name for which the time entries are being managed.',
    }
  },

  args: {
    permissions: {
      show: true,
      edit: true,
      disableActions: false
    },
    model: EmberObject.create({
      displayId: 123,
      // Add other necessary attributes and methods used in the component
    }),
    module: 'ticket'
  },
};