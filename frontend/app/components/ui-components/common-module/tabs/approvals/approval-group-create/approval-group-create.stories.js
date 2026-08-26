import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/common-module/tabs/approvals/approval-group-create',
  component: 'EntityDetailsApprovalsGroupCreate',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded}}
                  <UiComponents::CommonModule::Tabs::Approvals::ApprovalGroupCreate
                      @showCreateGroupModal={{this.showCreateGroupModal}}
                      @moduleName={{this.moduleName}}
                      @model={{this.model}}
                      @toggleCreateGroupModal={{this.toggleCreateGroupModal}} />
                {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Default',

  argTypes: {
    showCreateGroupModal: {
      description: 'Show or hide the component',
      type: 'boolean',
    },
    moduleName: {
      description: 'The name of the module: "ticket" or "change"',
      type: 'string',
    },
    model: {
      description: 'The data model of the entity: ticket model or change model',
      type: 'object',
    },
  },

  args: {
    showCreateGroupModal: true,
    moduleName: 'ticket',
    model: {},
  },
};