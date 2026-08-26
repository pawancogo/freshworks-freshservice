const ALERT_PLACEHOLDERS = [
  {
    value: '{{<module>.resource}}',
    name: 'resource',
    label: 'fs.common.placeholder.modules.alert.resource'
  },
  {
    value: '{{<module>.metric_name}}',
    name: 'metric_name',
    label: 'fs.common.placeholder.modules.alert.metric_name'
  },
  {
    value: '{{<module>.metric_value}}',
    name: 'metric_value',
    label: 'fs.common.placeholder.modules.alert.metric_value'
  },
  {
    value: '{{<module>.subject}}',
    name: 'subject',
    label: 'fs.common.placeholder.modules.alert.subject'
  },
  {
    value: '{{<module>.status}}',
    name: 'status',
    label: 'fs.common.placeholder.modules.alert.status'
  },
  {
    value: '{{<module>.severity}}',
    name: 'severity',
    label: 'fs.common.placeholder.modules.alert.severity'
  },
  {
    value: '{{<module>.integration_name}}',
    name: 'integration_name',
    label: 'fs.common.placeholder.modules.alert.integration_name'
  },
  {
    value: '{{<module>.node}}',
    name: 'node',
    label: 'fs.common.placeholder.modules.alert.node'
  },
  {
    value: '{{<module>.description}}',
    name: 'description',
    label: 'fs.common.placeholder.modules.alert.description'
  },
  {
    value: '{{<module>.id}}',
    name: 'id',
    label: 'fs.common.placeholder.modules.alert.id'
  }
]

const buildAlertConfig = (overrides = {}) => ({
  labelKey: 'fs.common.placeholder.nav_tabs.alert',
  type: 'static',
  placeholders: ALERT_PLACEHOLDERS.map((placeholder) => {
    const override = overrides[placeholder.name];
    return override ? { ...placeholder, ...override } : { ...placeholder };
  })
})

const ALERT = buildAlertConfig()

const ALERT_D42 = buildAlertConfig({
  resource: { label: 'fs.common.placeholder.modules.alert.alert_resource' }
})

const REQUESTER = {
  labelKey: 'fs.common.placeholder.nav_tabs.requester',
  type: 'static',
  placeholders: [
    {
      value: "{{ticket.requester.name}}",
      name: "contact_name",
      label: 'fs.common.placeholder.modules.requester.contact_name'
    },
    {
      value: "{{ticket.requester.firstname}}",
      name: "requester_first_name",
      label: 'fs.common.placeholder.modules.requester.requester_first_name'
    },
    {
      value: "{{ticket.requester.lastname}}",
      name: "requester_last_name",
      label: 'fs.common.placeholder.modules.requester.requester_last_name'
    },
    {
      value: "{{ticket.from_email}}",
      name: "req_email",
      label: 'fs.common.placeholder.modules.requester.req_email'
    },
    {
      value: "{{ticket.requester.phone}}",
      name: "requester_phone_no",
      label: 'fs.common.placeholder.modules.requester.requester_phone_no'
    },
    {
      value: "{{ticket.requester.address}}",
      name: "requester_address",
      label: 'fs.common.placeholder.modules.requester.requester_address'
    },
    {
      value: "{{ticket.requester.location_name}}",
      name: "requester_location_name",
      label: 'fs.common.placeholder.modules.requester.requester_location_name'
    }
  ]
}
const HELPDESK = {
  labelKey: 'fs.common.placeholder.nav_tabs.helpdesk',
  type: 'static',
  placeholders: [
    {
      value: "{{service_desk_name}}",
      name: "helpdesk_name",
      label: 'fs.common.placeholder.modules.helpdesk.helpdesk_name'
    }
  ]
}

const TICKET = {
  labelKey: 'fs.common.placeholder.nav_tabs.tickets',
  type: 'static',
  placeholders: [
    { value: "{{ticket.id}}",
      name: "display_id",
      label: 'fs.common.placeholder.modules.tickets.display_id'
    },
    {
      value: "{{ticket.url}}",
      name: "ticket_url",
      desc: "ticket_url_note",
      label: 'fs.common.placeholder.modules.tickets.ticket_url'
    },
    {
      value: "{{ticket.public_url}}",
      name: "ticket_public_url",
      desc: "ticket_public_url_note",
      label: 'fs.common.placeholder.modules.tickets.ticket_public_url'
    },
    {
      value: "{{ticket.portal_url}}",
      name: "ticket_portal_url",
      desc: "ticket_portal_url_note",
      label: 'fs.common.placeholder.modules.tickets.ticket_portal_url'
    },
    {
      value: "{{ticket.due_by_time}}",
      name: "due_by_time",
      label: 'fs.common.placeholder.modules.tickets.due_by_time'
    },
    {
      value: "{{ticket.tags}}",
      name: "tags",
      label: 'fs.common.placeholder.modules.tickets.tags'
    },
    {
      value: "{{ticket.latest_public_comment}}",
      name: "last_public_comment",
      label: 'fs.common.placeholder.modules.tickets.last_public_comment'
    },
    {
      value: "{{ticket.group.name}}",
      name: "group_name",
      label: 'fs.common.placeholder.modules.tickets.group_name'
    },
    {
      value: "{{ticket.agent.name}}",
      name: "agent_name",
      label: 'fs.common.placeholder.modules.tickets.agent_name'
    },
    {
      value: "{{ticket.agent.email}}",
      name: "agent_email",
      label: 'fs.common.placeholder.modules.tickets.agent_email'
    },
    {
      value: "{{ticket.department}}",
      name: "ticket_department",
      label: 'fs.common.placeholder.modules.tickets.ticket_department'
    },
    {
      value: "{{ticket.id_numeric}}",
      name: "ticket_orginal_id",
      label: 'fs.common.placeholder.modules.tickets.ticket_orginal_id'
    },
    {
      value: "{{ticket.department_head.name}}",
      name: "department_head_name",
      label: 'fs.common.placeholder.modules.tickets.department_head'
    },
    {
      value: "{{ticket.associated_asset_ids}}",
      name: "associated_asset_ids",
      label: 'fs.common.placeholder.modules.tickets.associated_asset_ids'
    },
    {
      value: "{{ticket.associated_asset_names}}",
      name: "associated_asset_names",
      label: 'fs.common.placeholder.modules.tickets.associated_asset_names'
    },
    {
      value: "{{ticket.acknowledged_by.name}}",
      name: "acknowledged_by_name",
      label: 'fs.common.placeholder.modules.tickets.acknowledged_by_name'
    },
    {
      value: "{{ticket.agent.id}}",
      name: "agent_id",
      label: 'fs.common.placeholder.modules.tickets.agent_id'
    },
  ]
}
const ATTACHMENTS = {
  labelKey: 'fs.common.placeholder.nav_tabs.attachments',
  type: 'static',
  placeholders: [
    {
      value: "{{include_attachments}}",
      name: "include_attachments",
      label: 'fs.common.placeholder.modules.attachments.include_attachments'
    }
  ]
}

const TICKET_FIELDS = {
  labelKey: 'fs.common.placeholder.nav_tabs.ticket_fields',
  type: 'dynamic'
}
// Example Added for ticket_fields as this needs to fetched dynamically
// const TICKET_FIELDS = { labelKey: '', type: 'dynamic', }

const REQUESTED_FOR = {
  labelKey: "fs.common.requested_for",
  type: 'dynamic'
}

const DYNAMIC_REQUESTER = {
  labelKey: 'fs.common.placeholder.nav_tabs.requester',
  type: 'dynamic'
}

const LIQUID_FILTERS_URL = "https://support.freshservice.com/en/support/solutions/articles/50000003382-powerful-placeholders-with-liquid-filters";

const PLACEHOLDERS_CONFIG = {
  alert: ALERT,
  requester: REQUESTER,
  requested_for: REQUESTED_FOR,
  ticket: TICKET,
  ticket_fields: TICKET_FIELDS,
  helpdesk: HELPDESK,
  alert_rules_alert : ALERT,
  alert_rules_alert_d42: ALERT_D42,
  attachments: ATTACHMENTS,
  dynamic_requester: DYNAMIC_REQUESTER
}

const PLACEHOLDERS_CONFIG_MODULE_NAME ={
  alert_rules_alert : 'alert',
  alert: 'ticket.primary_alert'
}

const USER_LOOKUP_DATASOURCES = [2, 3, 5];

export {
  PLACEHOLDERS_CONFIG,
  LIQUID_FILTERS_URL,
  USER_LOOKUP_DATASOURCES,
  PLACEHOLDERS_CONFIG_MODULE_NAME
}