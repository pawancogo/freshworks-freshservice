import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';

const createStoreMock = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    const ticketModel = store.createRecord('ticket', {
      id: 17,
      subject: 'Trackpad not working',
      human_display_id: 'INC-17',
    });
    this.set('ticketModel', ticketModel);
  });
};

export default {
  title: 'app-components/activities',
  component: 'AppComponentsActivities',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
					{{#if this.translationsLoaded}}
						<AppComponents::Activities
							@hasExport = {{this.hasExport}}
							@groupByDate = {{this.groupByTime}}
							@stickOnlyIfSelector = {{this.stickOnlyIfSelector}}
							@altParentElemSelector = {{this.altParentElemSelector}}
							@activityForModule = {{this.activityForModule}}
							@showLoadingAlways = {{this.showLoadingAlways}}
							@modelUsed = {{this.ticketModel}}
							@isHypertrailActivities = {{this.isHypertrailActivities}}
							@perPage = {{this.perPage}}
							@hasAutoRefresh = {{this.hasAutoRefresh}}
						/>
					{{/if}}
				`,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    hasExport: {
      description: 'true or false (to determine if can export activities)',
    },

    groupByTime: {
      description:
        'true or false (for true, will group activities by date, else group activities by today, yesterday, older)',
    },

    stickyOffsetTop: {
      description:
        'number (if sticky elem has any margin or padding top which affects the top)',

      type: 'number',

      control: {
        disable: true,
      },
    },

    customParentOffsetTop: {
      description:
        'number (can pass an custom offset top of parent elem, used to calculate when should start to stick)',

      type: 'number',

      control: {
        disable: true,
      },
    },

    scrollOnBody: {
      description:
        'true, if parent elem is non scrollable and scrolled by body, else false for scrollable parent elem',

      type: 'boolean',

      control: {
        disable: true,
      },
    },

    stickOnlyIfSelector: {
      description:
        '?uniqueSelector (needed only when scrollOnBody is true, used to avoid body scroll callbacks being executed when not needed)',

      type: 'string',

      control: {
        disable: true,
      },
    },

    altParentElemSelector: {
      description:
        '?uniqueSelector (needed only when scrollOnBody is true, used to change the parentElem from body to the given selector elem)',

      type: 'string',

      control: {
        disable: true,
      },
    },

    activityForModule: {
      description:
        '?moduleName (used for hypertrail activities to differentiate by module name, eg ticket, asset)',

      type: 'string',

      control: {
        disable: true,
      },
    },

    showLoadingAlways: {
      description: 'Shows loader even loading subsequent pages',

      type: 'boolean',

      control: {
        disable: true,
      },
    },

    modelUsed: {
      description:
        'Ember store model (if model is passed, can write memberAction for model and use it for fetchActivities)',

      type: 'object',

      control: {
        disable: true,
      },
    },

    isHypertrailActivities: {
      description:
        'true or false (true if uses hypertrail for activities, else false)',

      type: 'boolean',

      control: {
        disable: true,
      },
    },

    perPage: {
      description: 'number (used to denote perPage supported for pagination)',

      type: 'number',

      control: {
        disable: true,
      },
    },

    hasAutoRefresh: {
      description:
        'Auto refreshes the content based on the interval set in constants/activities',

      type: 'boolean',

      control: {
        disable: true,
      },
    },
  },

  args: {
    hasExport: true,
    groupByTime: true,
    stickyOffsetTop: 24,
    customParentOffsetTop: 212,
    scrollOnBody: true,
    stickOnlyIfSelector: '#panel_activities.selected',
    altParentElemSelector: '.page-content',
    activityForModule: 'ticket',
    showLoadingAlways: true,
    isHypertrailActivities: true,
    hasAutoRefresh: false,
    perPage: 20,
  },
};
