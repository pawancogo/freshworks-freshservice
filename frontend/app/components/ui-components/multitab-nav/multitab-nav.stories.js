import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';

export default {
  title: 'ui-components/multitab-nav',
  component: 'UiComponentsMultitabNav',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                  {{#if this.translationsLoaded}}
                    <UiComponents::MultitabNav 
                        @tabs={{this.tabs}}
                        @renderInPlace={{this.renderInPlace}}
                        @isStaticPaneRender={{this.isStaticPaneRender}}
                        @maxNavCount={{this.maxNavCount}}
                        @responsiveTabNav={{this.responsiveTabNav}}
                        @isVertical = {{this.isVertical}}
                        @destination = {{this.destination}}
                        as |parentNav|> 
                            {{#each parentNav.tabs as |tab|}}
                                <UiComponents::MultitabPane
                                    @setPaneReference={{parentNav.setPaneReference}}
                                    @contextFor={{tab.name}}
                                    @paneId={{parentNav.id}} >
                                    <span>{{tab.name}}</span>
                                    {{component tab.component
                                      model = this.model
                                      updateTabCount = parentNav.updateTabCount
                                      updateTabTitle = parentNav.updateTabTitle
                                      currentTab = parentNav.currentTab}}                           
                                </UiComponents::MultitabPane>
                            {{/each}}
                        </UiComponents::MultitabNav>
                    {{/if}}
                    `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    renderInPlace: {
      description:
        'Set this to true if you want to disable the usage of a ember wormhole for rendering the tabs. Set it to false if you want to render it inside wormhole.',

      type: 'boolean',
    },

    destination: {
      description: `Specifies the name of the container where the tabs are rendered when 'renderInPlace' is set to false.`,

      type: 'string',

      control: {
        disable: true,
      },
    },

    tabs: {
      description: 'List of tabs to be rendered in the navigation bar',

      type: 'array',
    },

    isStaticPaneRender: {
      description:
        'If set to true, explicit definitions of the pane and its inner components are required. If set to false, you can add the pane component name to the constants/common/components-for-tabs.js file to simplify the configuration.',

      type: 'boolean',

      control: {
        disable: true,
      },
    },

    module: {
      description:
        'This parameter is required when @isStaticPaneRender is set to false. It specifies configuration that is necessary for rendering the panes.',

      type: 'string',
    },

    maxNavCount: {
      description:
        'Specifies the maximum count of tabs to be displayed. If the number of tabs exceeds the maximum count set, a dropdown menu(more) for the excess tabs will be rendered.',

      type: 'number',
    },

    isVertical: {
      description:
        'By default, the navigation bar is displayed in a horizontal layout. Set this parameter to true to change the layout to vertical.',

      type: 'boolean',
    },

    responsiveTabNav: {
      description:
        'When set to true, the multi-tab navigation bar becomes responsive and adapts its layout based on the screen size. ',

      type: 'boolean',
    },

    responsiveTabNavConfig: {
      description:
        'To accurately calculate the width of the tabs, certain configurations related to tab fonts, padding width, and other relevant parameters are required when responsiveTabNav is set to true',

      type: 'object',

      control: {
        disable: true,
      },
    },

    model: {
      table: {
        disable: true,
      },
    },
  },

  args: {
    model: {
      id: 12,
      requester_id: 1,
      responder_id: null,
      status: 2,
      source: 2,
      spam: false,
      deleted: false,
      created_at: '2021-06-25T14:12:59+05:30',
      updated_at: '2021-06-25T14:12:59+05:30',
      subject: 'Request for Support : Zoom Pro',
      display_id: 12,
      group_id: null,
      due_by: '2021-06-30T11:12:59+05:30',
      fr_due_by: '2021-06-28T13:12:59+05:30',
      is_escalated: false,
      fr_escalated: false,
      is_editable: true,
      description:
        "<div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;'><p>I need zoom pro access?</span></p>\n</div>\n</div>\n</div>",
      description_text: 'I need zoom pro access?',
      priority: 2,
      to_emails: null,
      email_config_id: null,
      cc_emails: [],
      type: 'Service Request',
      category: null,
      sub_category: null,
      item_category: null,
      state: 'new',
      sla_status: 'Due in 5 days',
      requested_for_id: 1,

      requested_for: {
        avatar_url: null,
        deleted: false,
        email: 'Support@yopmail.com',
        first_name: 'Support',
        forgotten: false,
        id: 1,
        job_title: '',
        last_name: '',
        location_id: 1,
        name: 'Support',
        phone: '44345677889',
        reporting_manager_id: null,
        vip_user: true,
      },

      human_display_id: 'SR-9',

      stats: {
        closed_at: null,
        resolved_at: null,
        status_updated_at: '2021-11-25T21:41:17+05:30',
        updated_at: '2021-11-25T21:41:17+05:30',
        pending_since: '2021-11-25T21:54:57+05:30',
      },

      tasks: A([]),
    },

    renderInPlace: true,
    isStaticPaneRender: true,
    maxNavCount: 4,
    responsiveTabNav: false,
    isVertical: false,
    destination: 'root',

    tabs: [
      {
        name: 'impacted_services',
        render: true,
        count: 0,
        component: 'ui-components/common-module/tabs/impacted-services',
      },
      {
        name: 'alerts',
        render: true,
        count: 0,
        component: 'module-tickets/details/tabs/alerts',
      },
      {
        name: 'associations',
        render: true,
        count: 0,
        component: 'ui-components/common-module/tabs/associations',
      },
    ],
  },
};
