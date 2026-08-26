import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';


const createStoreMock = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    store.createRecord('location', {
      id: 1,
      name: 'testloc',
      locationPath: 'Path for Location',
    });
    store.createRecord('user', {
      id: 2,
      name: 'Fs Agent 2',
      email: 'fsAgent2@freshservice.com',
    });
    const nativeIntegration = context.lookup('service:nativeIntegration');
    this.set('loaded', false);
    await nativeIntegration.fetchInstalledApplications.perform('ticket');
    this.set('loaded', true);
    return true;
  });
};

export default {
  title: 'app-components/requester-info',
  component: 'AppComponentsRequesterInfo',
};

// This story is an example of a component that requires few records to be already present in the store
export const Default = {
  // below we have added 'ember-testing' container as 'ember-modal-dialog' defaults to 'ember-testing' as root container if 'test:true' is passed.
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                <div id='ember-testing'>
                    <div class='tcpr-widgets'>
                        {{#if loaded}}
                            <AppComponents::RequesterInfo
                                @ticketModel = {{ticketModel}}
                                @moduleLocation = {{moduleLocation}}
                                @listAppsFetched = {{listAppsFetched}}
                                @updateConversationList = {{updateConversationList}} />
                        {{/if}}
                    </div>
                </div>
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
    ticketModel: {
      type: {
        name: 'object',
        required: true,
      },

      description: 'Ticket Model Instance',
    },

    moduleLocation: {
      control: {
        disable: true,
      },

      description: 'Location of the module from where this app is loaded',
    },

    listAppsFetched: {
      type: 'boolean',

      control: {
        disable: true,
      },

      description:
        'Shows the list of apps that are loaded once this flag is enabled',
    },

    updateConversationList: {
      type: 'event',

      control: {
        disable: true,
      },

      description: 'Callback function triggered to show recent conversations',
    },
  },

  args: {
    ticketModel: {
      requester: {
        id: 1,
        locationId: 1,
        displayName: 'FS Agent',
        email: 'fsagent@freshservice.com',
        phoneNumber: '9988324324',
        workPhoneNumber: '9988324324',
        reportingManagerId: 2,
      },
    },

    moduleLocation: 'ticket_sidebar',
    listAppsFetched: true,
  },
};
