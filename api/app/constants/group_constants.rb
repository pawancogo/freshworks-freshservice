module GroupConstants
  ARRAY_FIELDS = %w(members observers).freeze

  # FIELDS AND FIELDS_WITHOUT_TICKET_ASSIGN are used to ensure that we permit only these variables in the request 

  FIELDS = (%w(name description escalate_to unassigned_for auto_ticket_assign business_hours_id restricted leaders approval_required) | ARRAY_FIELDS).freeze

  FIELDS_WITHOUT_TICKET_ASSIGN = (%w(name description escalate_to unassigned_for business_hours_id restricted leaders approval_required) | ARRAY_FIELDS).freeze

  UNASSIGNED_FOR_MAP = { '15m' => 900, '30m' => 1800, '1h' => 3600, '2h' => 7200, '4h' => 14_400,
                         '8h' => 28_800, '12h' => 43_200, '1d' => 86_400, '2d' => 172_800, '3d' => 259_200, nil => 1800 }.freeze
  ATTRIBUTES_TO_BE_STRIPPED = %w(name).freeze

  UNASSIGNED_FOR_ACCEPTED_VALUES = UNASSIGNED_FOR_MAP.keys.compact.freeze

  # FIELD_MAPPINGS is used to change the variable names during error hash creation

  FIELD_MAPPINGS = {
     assign_time: :unassigned_for, ticket_assign_type: :auto_ticket_assign, business_calendar_id: :business_hours_id
  }.freeze

  SHOW_FIELDS = ['include']
  ALLOWED_INCLUDE_PARAMS = %w(business_calendar iris_agent_ids members_count).freeze
  MEMBERS_MAX_PER_PAGE = 300

  TEMPLATE_DEFAULT_AGENT_GROUPS_WITH_DESCRIPTION = {
    itsm: {
      it: [
        ['Incident Team', 'Incident Management Team'],
        ['Major Incident Team', 'Major Incident Management Team'],
        ['Service Request Fulfillment Team', 'Service Request Fulfillment Team'],
        ['Problem Management Team', 'Problem Management Team'],
        ['Change Team', 'Change Management Team'],
        ['Release Team', 'Release Management Team'],
        ['Database Team', 'Database Management Team'],
        ['Hardware Team', 'Hardware Management Team'],
        ['Capacity Management Team', 'Capacity Management Team'],
        ['Supplier Management Team', 'Supplier Management Team'],
        ['Service Design Team', 'Service Design Team'],
        ['Software Team', 'Software Team'],
        ['Network Team', 'Network Team'],
        ['Helpdesk Monitoring Team', 'Helpdesk Monitoring Team']
      ],
      hr: [
        ['Benefits and Compensation Team', 'Benefits and Compensation Team'],
        ['Employee Relations Team', 'Employee Relations Team'],
        ['Employee Onboarding and Offboarding Team', 'Employee Onboarding and Offboarding Team'],
        ['Talent Management Team', 'Talent Management Team'],
        ['HR Operations Team', 'HR Operations Team']
      ],
      facilities: [
        ['Workplace Services Team', 'Workplace Services Team'],
        ['Workplace Maintenance Team', 'Workplace Maintenance Team'],
        ['Travel Desk Team', 'Travel Desk Team'],
        ['Workplace Security Team', 'Workplace Security Team']
      ],
      finance: [
        ['Payroll Team', 'Payroll Team'],
        ['Accounts Payable Team', 'Accounts Payable Team'],
        ['Accounts Receivable Team', 'Accounts Receivable Team']
      ],
      legal: [
        ['Vendor Legal Documents Review Team', 'Vendor Legal Documents Review Team'],
        ['Customer Legal Documents Review Team', 'Customer Legal Documents Review Team'],
        ['Legal Request Management Team', 'Legal Request Management Team']
      ],
      all_purpose: [
        ['Equipment Management Team', 'Equipment Management Team'],
        ['Applications Management Team', 'Applications Management Team'],
        ['Request Management Team', 'Request Management Team']
      ],
      blank_template: []
    },
    msp: {
      it: [
        ['Incident Team', 'Resolves IT incidents quickly to minimize downtime'],
        ['Service Delivery Team', 'Ensures consistent and efficient delivery of IT services'],
        ['Security Operations Team', 'Monitors and responds to security threats and incidents'],
        ['Technology Projects Team', 'Plans and executes IT projects that align with business goals'],
        ['Application Support Team', 'Provides technical support for software application issues'],
        ['Helpdesk Monitoring Team', 'Tracks and manages incoming helpdesk requests efficiently'],
        ['Infrastructure Team', 'Maintains and optimizes core IT hardware and software'],
        ['Network Team', 'Ensures network reliability, optimal performance, and connectivity']
      ]
    }
  }
end.freeze
