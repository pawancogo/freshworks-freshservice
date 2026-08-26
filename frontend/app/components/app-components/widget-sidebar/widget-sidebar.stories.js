import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'app-components/widget-sidebar',
  component: 'AppComponentsWidgetSidebar',
  parameters: {
    docs: {
      description: {
        component: "The Widget Sidebar component is designed to provide a customizable sidebar for displaying various widgets. It supports dynamic loading of widgets and can be tailored to fit different modules and pages within the application."
      }
    },
  }
};

const mockCurrentUser = () => {
  return on("init", async function () {
    const context = getOwner(this);
    const currentUser = context.lookup("service:current-user");

    setProperties(currentUser, {
      hasAbility: () => true,
      getPrivilegedWorkspaces: () => [{ id: 1 }]
    });
  });
};

const mockNativeIntegration = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const nativeIntegration = context.lookup('service:native-integration');
    setProperties(nativeIntegration, {
      installedApps: ['jira', 'freshdesk']
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <AppComponents::WidgetSidebar
            @module={{this.module}}
            @page={{this.page}}
            @className={{this.className}}
            @defaultWidgetIcons={{this.defaultWidgetIcons}}
            @defaultSelectedWidget={{this.defaultSelectedWidget}}
            @applicationWidgetIcon={{this.applicationWidgetIcon}}
            @nativeSidebarSupportedApps={{this.nativeSidebarSupportedApps}}
            @sidebarLoading={{this.sidebarLoading}}>
          </AppComponents::WidgetSidebar>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockCurrentUser: mockCurrentUser(),
        mockNativeIntegration: mockNativeIntegration()
      },
    };
  },

  name: 'Default',

  argTypes: {
    module: {
      type: 'string',
      description: 'The module name for which the sidebar is being used.',
      control: false
    },
    page: {
      type: 'string',
      description: 'The page name within the module where the sidebar is displayed.',
      control: false
    },
    className: {
      type: 'string',
      description: 'Additional CSS classes to apply to the sidebar.',
      control: false
    },
    defaultWidgetIcons: {
      type: 'array',
      description: 'Array of default widget icons and their configurations.'
    },
    defaultSelectedWidget: {
      description: 'The widgetId of the widget that should be selected by default.',
      type: 'select',
      options: ['ticket-summary-widget', 'req-info-widget', 'oncall-details-widget', 'post-incident-report', 'collaboration-widget', 'properties-widget', 'time-entries-widget']
    },
    applicationWidgetIcon: {
      type: 'object',
      description: 'Configuration for the application widget icon.'
    },
    nativeSidebarSupportedApps: {
      type: 'array',
      description: 'List of native apps supported in the sidebar.'
    },
    sidebarLoading: {
      type: 'boolean',
      description: 'Indicates if the sidebar is in a loading state.'
    }
  },

  args: {
    module: 'change',
    page: 'details',
    className: 'tcpr-details-sidebar',
    defaultWidgetIcons: [
      {
        id: 'summaryWidget',
        widgetId: 'ticket-summary-widget',
        default: true,
        isAccordion: false,
        widgetClass: "ticket-summary-icon ticket-quick-icon ticket-default-icon",
        svgName: "summary-info",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.common.summary.title"
      },
      {
        id: 'reqInfoWidget',
        widgetId: 'req-info-widget',
        default: true,
        isAccordion: false,
        widgetClass: "ticket-req-info-icon ticket-quick-icon ticket-default-icon",
        svgName: "person",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.common.requester_info"
      },
      {
        id: 'oncallDetailsWidget',
        widgetId: 'oncall-details-widget',
        default: true,
        isAccordion: false,
        widgetClass: "ticket-req-info-icon ticket-quick-icon ticket-default-icon",
        svgName: "group",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.tickets.oncall_details.responders"
      },
      {
        id: 'postIncidentReportWidget',
        widgetId: 'post-incident-report',
        default: true,
        isAccordion: true,
        widgetClass: "ticket-post-incident-report-icon no-fill ticket-quick-icon ticket-default-icon",
        svgName: "report",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.tickets.post_incident_report.title"
      },
      {
        id: 'collaborationWidget',
        widgetId: 'collaboration-widget',
        default: true,
        isAccordion: true,
        widgetClass: "ticket-collaboration-icon ticket-quick-icon ticket-default-icon",
        svgName: "chat",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.collaborate.title"
      },
      {
        id: 'propertiesWidget',
        widgetId: 'properties-widget',
        default: true,
        isAccordion: true,
        widgetClass: "ticket-properties-icon ticket-quick-icon ticket-default-icon",
        svgName: "properties-edit",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.tickets.properties"
      },
      {
        id: 'timeEntriesWidget',
        widgetId: 'time-entries-widget',
        default: true,
        isAccordion: true,
        widgetClass: "ticket-time-entries-icon ticket-quick-icon ticket-default-icon",
        svgName: "scheduled",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.common.time_entries.title"
      }
    ],
    defaultSelectedWidget: 'ticket-summary-widget',
    applicationWidgetIcon: {
      id: '',
      svgName: '',
      widgetClass: 'ticket-quick-icon',
      tooltipText: '',
      tooltipClass: 'info-tooltip-container quick-action-tooltip'
    },
    nativeSidebarSupportedApps: ['jira', 'freshdesk'],
    sidebarLoading: false
  },
};