import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/common-module/tabs/approvals/approval-chain-list',
  component: 'EntityDetailsApprovalChainList',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded}}
                  <div id="entity-approval-tab">
                    <UiComponents::CommonModule::Tabs::Approvals::ApprovalChainList 
                      @model					= {{this.model}} 
                      @modelType			= {{this.modelType}} 
                      @moduleName			= {{this.moduleName}} 
                      @approvalChains	= {{this.approvalChains}} />
                  </div>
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
    approvalChains: {
      description: 'List of approval chains',
      type: 'array',
    },
    moduleName: {
      description: 'The name of the module: "ticket" or "change"',
      type: 'string',
    },
    modelType: {
      description: 'Pluralized name of the module: "tickets" or "changes"',
      type: 'string',
    },
    model: {
      description: 'The data model of the entity: ticket model or change model',
      type: 'object',
    },
  },

  args: {
    moduleName: 'ticket',
    modelType: 'tickets',
    model: {},
    approvalChains: [
        {
            id: 1,
            approval_status: 2,
            approval_type: 1,
            approval_groups: [
                {
                    id: 1,
                    name: 'First group',
                    approval_status: 2,
                    approval_type: 1,
                    approvals: [
                        {
                            id: 1,
                            member_id: 2,
                            user_id: 1,
                            remark: [],
                            status: {
                                id: 5,
                                name: 'peer_responded'
                            },
                            type: {
                                id: 1,
                                name: 'everyone'
                            },
                            last_reminded_at: null,
                            ticket_id: 1,
                            member: {
                                id: 2,
                                name: 'Agent 1',
                                avatar_url: null
                            }
                        }
                    ],
                    created_by: {
                        id: 1,
                        name: 'Agent 2'
                    }
                }
            ]
        }
    ],
  },
};