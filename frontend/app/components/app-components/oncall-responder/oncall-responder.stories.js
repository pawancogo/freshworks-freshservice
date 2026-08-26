import { hbs } from 'ember-cli-htmlbars';

import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';

const createStoreMock = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const agentGroupService = context.lookup('service:agentsGroups');
    this.set('agentGroupService', agentGroupService);
    return true;
  });
};

export default {
  title: 'app-components/oncall-responder',
  component: 'AppComponentsOncallResponder',
  parameters: {
    docs: {
      description: {
        component: "This component used to show the information regarding on-call responder's agentGroup, status and shifts."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded }}
                    {{#if agentGroupService.isFinished }}
                        <AppComponents::OncallResponder
                            @responderModel={{responder}}
                        />
                    {{/if}}
                {{/if}}
            `,

      context: {
        ...args,
        createStoreMock: createStoreMock(),
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    responder: {
      type: 'object',

      description:
        "Responder object, which contains information about the responder's group, agent, status and shifts",
    },
  },

  args: {
    responder: {
      acknowledgedAt: '2023-05-26T06:28:45Z',
      acknowledgedBy: 4,
      group_id: 5,

      shifts: [
        {
          id: 267,
          name: 'Daily shift',
        },
      ],

      status: {
        id: 2,
      },

      updatedAt: '2023-05-26T06:28:45Z',
    },
  },
};
