

import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import { pluralize } from 'ember-inflector';

export default {
  title: 'ui-components/common-module/tabs',
  component: 'UiComponentsCommonModuleTabsAssociations',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
                <div class='ticket-show-page'>
                  <div class='page-layout-content'>
                    <div class='page-content page-content-with-sidebar'>
                      <div class='ticket-details-page-content'>
                        <div class='pane-content'>
                          <div class='tab-pane-content selected'>
                            <section class='child-tickets-wrapper association-wrapper'>
                              <UiComponents::CommonModule::Tabs::Associations
                                @moduleName={{this.moduleName}}
                                @parentModel={{this.parentModel}}
                                @additionalOps={{this.additionalOps}}
                                @updateTabCount={{this.updateTabCount}}
                                @page={{this.page}}
                                @eventType={{this.eventType}}
                                @restrictBusinessAgentAccess={{this.restrictBusinessAgentAccess}}
                                as |associations|>
                                  <associations.draw>
                                    {{#each this.config.cardConfigs as |config|}}
                                      {{#if config.renderAsCard}}
                                        <associations.card
                                          @config={{config}}				
                                          @detachCallBack={{this.detachAssociatedItem}}
                                          @associationCollection={{this.associationCollection}}
                                          @isCardEmpty={{this.isCardVoid}}/>
                                      {{/if}}
                                    {{/each}}
                                  </associations.draw>
                              </UiComponents::CommonModule::Tabs::Associations>
                            </section>
                          </div>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              {{/if}}`,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    moduleName: {
      description: 'Name of the module',

      type: 'string',
    },

    parentModel: {
      description: 'Pass model object',

      type: 'object',
    },

    page: {
      description:
        'Pass eventType for ticket MKP event otherwise ignore this attribute',

      type: 'string',
    },

    eventType: {
      description:
        'Pass eventType for ticket MKP event otherwise ignore this attribute',

      type: 'string',
    },

    restrictBusinessAgentAccess: {
      description: 'Pass restrictBusinessAgentAccess from parent',

      type: 'boolean',
    },

    additionalOps: {
      description:  'These contain all the config which is passed from the parent',

      control: {
        disable: true,
      },

      type: 'object',
    },

    updateTabCount: {
      description: '',

      type: 'callback',
    },
  },

  // MKP
  args:
    // translation keys
    // permissions
    {
      moduleName: 'ticket',

      additionalOps: {
        associatedModules: () => {},
        detachAssociatedModules: () => {},
        switchToAssociationsTab: () => {},
        showDropdown: true,

        cardConfigs: [
          {
            moduleName: 'ticket',

            parentModel: {
              id: 1,
              plannedEndDate: new Date(),
              humanDisplayId: 'PRB-15',
              subject: 'Unable to reach email server',
              requester: {},
              createdAt: Date.now(),
              status: 1,
              statusName: 'Open',
              priorityName: 'Low',
              type: 'Incident',
            },

            entityUrl(entity, subModuleName) {
              if (subModuleName === 'purchase_order') {
                return `/a/purchase_orders/${entity.id}`;
              }

              return `/itil/${pluralize(subModuleName)}/${entity.id}`;
            },

            subModuleName: 'problem',
            subModuleType: null,
            subModuleConfig: null,
            testId: 'problem-form',
            isLink: false,
            linkConfig: null,
            fieldsMap: null,
            fieldConfig: null,
            multiple: false,
            showCardDetailInfo: true,
            isEntityClosed: (model) => model.status === 3,
            urlBasePath: '/itil/problems',
            eventType: 'problemAssociated',
            cardTitle: 'Problem',
            label: 'Problem',
            subLabel: null,
            modalTitle: 'Problem',
            newFormLabel: 'New form',
            existingModuleLabel: 'Existing list',
            canShowInDropdown: true,
            canCreate: true,
            canLinkExisting: true,
            showCardLink: true,
            showDeleteBtn: true,
            renderAsCard: true,
          },
        ],

        cardCount: 1,
        associatedModulesList: [],
      },

      parentModel: {
        id: 1,
        plannedEndDate: new Date(),
        humanDisplayId: 'PRB-15',
        subject: 'Unable to reach email server',
        requester: {},
        createdAt: Date.now(),
        status: 1,
        statusName: 'Open',
        priorityName: 'Low',
        type: 'Incident',
      },

      updateTabCount: action('updateTabCount'),
    },
};
