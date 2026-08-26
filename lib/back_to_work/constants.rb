# frozen_string_literal: false
module BackToWork::Constants
  SERVICE_CATEGORY = { name: 'Return to Work', description: 'Manage a safe return for your workforce with ready to use service items'}.freeze

  def service_items
    [
      {
        name: 'Entry/Exit Screening',
        description: 'Use this form to screen employees based on their health conditions',
        short_description: 'Employee Entry/Exit Screening',
        icon_name: 'entry-exit',
        fields: [
          {
            label: 'Employee Name',
            lookup_field_type: 'all_users',
            type: :custom_lookup_bigint,
            required: true,
          },
          {
            label: 'Entry/Exit?',
            choices: [ { value: 'Entry', position: 1 }, { value: 'Exit', position: 2 } ],
            type: :custom_dropdown,
            required: true,
            section_fields: [
              {
                label: 'Enter the Employee\'s Reference Ticket Number',
                type: :custom_big_number,
                required: true,
                placeholder: 'Enter only the digits in the ticket ID. Example: 21 for #SR-21'
              }
            ]
          },
          {
            label: 'Is the employee experiencing any symptoms? (Fatigue/Dry Cough/Sore Throat/Change in Appetite)',
            choices: [ { value: 'Yes', position: 1 }, { value: 'No', position: 2 } ],
            type: :custom_dropdown,
            required: true,
          },
          {
            label: 'Enter Employee\'s Temperature ',
            choices: [ { value: 'Farenheit', position: 1 }, { value: 'Celsius', position: 2 } ],
            type: :custom_dropdown,
            required: true,
            section_fields: [
              {
                label: 'Body Temperature (F)',
                type: :custom_decimal,
              },
              {
                label: 'Body Temperature (C)',
                type: :custom_decimal,
              }
            ]
          }
        ]
      },
      {
        name: 'Request Workplace Entry',
        description: 'This request form enables us to evaluate your readiness to get back to your workplace',
        short_description: 'Gauge your readiness to return',
        icon_name: 'return-to-work',
        fields: [
          {
            label: 'Employee Name',
            lookup_field_type: 'all_users',
            type: :custom_lookup_bigint,
            required: true,
          },
          {
            label: 'Start Date',
            type: :custom_date_time,
            required: true,
            field_options: { 'date_only' => 'true' }
          },
          {
            label: 'Please select the relevant travel and exposure detail',
            choices: [
              { value: 'No Travel History', position: 1 },
              { value: 'No contact with anyone with symptoms', position: 2 },
              { value: 'History of travel to areas marked unsafe under travel advisory in the last 14 days', position: 3, dependent_ids: {} },
              { value: 'Close contact with a person with Fever and Cough in the last 14 days', position: 4, dependent_ids: {} }
            ],
            type: :custom_dropdown,
            required: true,
            section_fields: [
              {
                label: 'Have you exhibited any symptoms in the last 14 days?',
                type: :custom_dropdown,
                field_options: {},
                choices: [
                  { value: 'Yes', position: 1, dependent_ids: {} },
                  { value: 'No', position: 2, dependent_ids: {} }
                ],
                position: 1,
              },
              {
                label: 'Have you exhibited any symptoms in the last 14 days?',
                type: :custom_dropdown,
                choices: [
                  { value: 'Yes', position: 1, dependent_ids: {} },
                  { value: 'No', position: 2, dependent_ids: {} }
                ],
                same_field: 'true'
              }
            ]
          }
        ]
      },
      {
        name: 'Disposable Gloves',
        description: 'Request for Disposable Gloves',
        icon_name: 'gloves',
      },
      {
        name: 'N95 Masks',
        description: 'Request for N95 Face Masks',
        icon_name: 'n95-mask',
      },
      {
        name: 'Safety Glasses',
        description: 'Request for Safety glasses',
        icon_name: 'safety-glasses',
      },
      {
        name: 'Request PPE',
        description: 'Request for PPE such as Gloves, Masks & Safety Glasses',
        package: true,
        icon_name: 'ppe-kit',
        additional_items: {
          'Disposable Gloves' => false,
          'N95 Masks' => false,
          'Safety Glasses' => false
        }
      }
    ].freeze
  end

  def catalog_items_id
    @catalog_items_id ||= {}
  end

  def data_ids
    @data_ids ||= Hash.new { |h, k| h[k] = [] }
  end

  def account
    Account.current
  end

  def set_primary_workspace_as_current
    account.workspaces.where(primary: true).first.make_current
  end

  def current_workspace_id
    Workspace.current.display_id
  end

  def workflows
    field_labels = data_ids['field_labels']
    [
      {
        name: 'Request Workplace Entry', description: 'Manage the workflows behind approving employees request to return to work',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 1, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 40002 => { c: '3', r: '2' }, 40003 => { c: '4', r: '2' }, 40004 => { c: '3', r: '3' }, 20002 => { c: '2', r: '1' }, 40005 => { c: '5', r: '2' } },
        events:
        [
          {
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [ { name: 'service_request', value: 'create' } ] },
            flow: { 1 => 20002, 20001 => { 0 => 40002, 1 => 40001 }, 40002 => 2, 20002 => { 1 => 20001} },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20001,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[1][:name]],
                                 subconditions: { catalog_items_id[service_items[1][:name]] => [ { name: field_labels[service_items[1][:fields][2][:label]], operator: 'includes', value: ['History of travel to areas marked unsafe under travel advisory in the last 14 days', 'Close contact with a person with Fever and Cough in the last 14 days'],
                                                                                                   field_type: 'custom_dropdown' } ] } },
                               { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[1][:name]],
                                 subconditions: { catalog_items_id[service_items[1][:name]] => [ { name: field_labels[service_items[1][:fields][2][:section_fields][0][:label]], operator: 'is', value: 'Yes',
                                                                                                   field_type: 'custom_dropdown' } ] } }
                               ] },
                label: 'Validate employee\'s travel and exposure detail',
              },
              {
                wf_node: 20002,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[1][:name]],
                                 subconditions: {} } ] },
                label: 'Requested items includes Request Workplace Entry',
              },
              {
                wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_email_to_requester', email_from: helpdesk_email, email_subject: '<Rejection Subject>', email_body: '<p style="margin-bottom:15px;"><span style=""> </span></p><p dir="ltr"><span style=""><span style="">Hi {{ticket.requester.name}},</span></span></p><p dir="ltr"><span style=""><span style=""><br></span></span></p><p dir="ltr"><span style=""><span style="">Sorry, your request for workplace entry is rejected. Please try again when you\'re ready for entry.</span></span></p><p dir="ltr"><span style=""><span style=""><br></span></span></p><p dir="ltr"><span style=""><span style="">For more queries about your request, please use the following link to respond to your ticket and we\'ll get back shortly. </span></span></p><p dir="ltr"><span style="">{{ticket.url}}</span><br></p><p dir="ltr"><span style=""><br></span></p><p dir="ltr"><span style=""><span style="">Thank you.</span></span></p><p style="margin-bottom:15px;"><br></p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'RTW-REJECT' }, { name: 'add_note', body_html_add_note3: 'REJECTED {{ticket.requester.name}}\'s entry request is rejected. ', identity: 'add_note3' },
                                                     { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['-3'], 'rg_list' => [] }, email_subject: '{{ticket.requester.name}} was rejected return', email_body: '<p>Hi&nbsp;{{ticket.actual_requester.reporting_manager.name}}</p><p><br></p><p>The workplace entry request placed by {{ticket.requester.name}} was rejected. Please plan your work schedules accordingly.&nbsp;</p><p><br></p><p dir="ltr" style=""><span style="font-size: 14px;"><span style="font-size: 14px;">For more queries about your team member\'s request, please use the following link to respond to the ticket and we\'ll get back shortly.</span></span></p><p dir="ltr" style=""><span style="font-size: 14px;">{{ticket.url}}</span></p><p><br>Thank you.</p>' }
                                                     ] },
                label: 'Send Rejection Email',
              },
              {
                wf_node: 40002,
                data: { target: 'ticket', actions: [ { name: 'send_approval_mail', email_from: helpdesk_email, value: '-3' } ] },
                additional_config: { type: 1 },
                label: 'Send Approval Mail to Reporting Manager'
              }
            ]
          },

          {
            wf_node: 2,
            data: { performer: { 'type' => '3' }, events: [ { name: 'approval_status', from: '--', to: '--' } ] },
            label: 'Approval',
            flow: { 2 => { 1 => 40003, 2 => 40004 }, 40003 => 40005 },
            additional_config: { visible: 0, type: 1 },
            nodes: [
              {
                wf_node: 40003,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['-5'], 'rg_list' => [] }, email_subject: '{{ticket.id}} - Your workplace entry request is approved',
                                                       email_body: '<p style="margin-bottom:15px;"><span style="">Hi&nbsp;</span><span style="">{{ticket.requester.name}},</span></p><p style="margin-bottom:15px;"><span style="">Your request for workplace entry is approved. Please present your reference number</span><span style="">:&nbsp;{{ticket.id}}</span><span style="">&nbsp;at the gate for a safe entry.&nbsp;&nbsp;</span></p><p style="margin-bottom:15px;"><span style="">For more queries about your entry, please use the following link to respond to your ticket and we\'ll get back shortly.&nbsp;</span></p><p style="margin-bottom:15px;">{{ticket.url}}<span style=""><br></span></p><p style="margin-bottom:15px;">Thank you.</p>' },
                                                     { name: 'add_tag', value: 'RTW-ADMIT' },
                                                     { name: 'add_note', body_html_add_note2: 'APPROVED {{ticket.requester.name}}\'s request for workplace entry is approved.', identity: 'add_note2' },
                                                     ] },
                label: 'Send Acceptance Email to Employee',
              },
              {
                wf_node: 40004,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['-5'], 'rg_list' => [] }, email_subject: '<Rejection Subject>', email_body: '<p style="margin-bottom:15px;"><span style=""> </span></p><p dir="ltr"><span style=""><span style="color: rgb(0, 0, 0);">Hi {{ticket.requester.name}},</span></span></p><p style="margin-bottom:15px;"><span style=""> </span></p><p dir="ltr"><span style=""><span style="color: rgb(0, 0, 0);">Sorry, your request for workplace entry was rejected by your manager.</span></span></p><p style="margin-bottom:15px;"><span style=""> </span></p><p dir="ltr"><span style=""><span style="color: rgb(0, 0, 0);">For more queries about your request, please use the following link to respond to your ticket and we\'ll get back shortly.</span></span></p><p dir="ltr"><span style=""><span style="color: rgb(0, 0, 0);">{{ticket.url}}</span></span></p><p style="margin-bottom:15px;"><span style=""> </span></p><p dir="ltr"><span style=""><span style="color: rgb(0, 0, 0);">Thank you.</span></span></p><p></p><p style="margin-bottom:15px;"><img id="cursor" width="0" height="0" rel="cursor" src="data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==" style="display: none;"><br></p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'RTW-REJECT' },
                                                     { name: 'add_note', body_html_add_note3: 'Sorry, your request for workplace entry was rejected by your manager.', identity: 'add_note3' }
                                                     ] },
                label: 'Rejection'
              },

              {
                wf_node: 40005,
                data: { target: 'ticket', actions: [ { name: 'add_task', title: 'Allotting Workspaces', note: 'Please allocate a workspace for the employee',
                                                       group_belongs: '', assign_to: '', due_in: '1800', notify_before: '0',
                                                       add_task0: 'Workspace Allocation', identity: 'add_task0' }
                                                     ] },
                label: 'Task for Workspace Allocation',
              },
            ]
          }

        ]
      },

      {
        name: 'Screening : Enter Office', description: 'Manage employees entry at the workplace premises with workflows to validate their health conditions.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 2, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1' }, 20004 => { c: '2', r: '1' }, 20001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 20002 => { c: '3', r: '2' }, 40002 => { c: '4', r: '2' }, 20003 => { c: '3', r: '3' }, 40004 => { c: '4', r: '3' } },
        events:
        [
          {
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [ { name: 'service_request', value: 'create' } ] },
            flow: { 1 => 20004, 20004 => { 1 => 20001 }, 20001 => { 0 => 20002, 1 => 40001 }, 20002 => { 0 => 20003, 1 => 40002 }, 20003 => { 1 => 40004 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20004,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][1][:label]], operator: 'is', value: 'Entry',
                                                                                                   field_type: 'custom_dropdown' } ] } } ] },
                label: 'Requested items includes any screening: entry/exit form'
              },
              {
                wf_node: 20001,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][3][:section_fields][0][:label]], operator: 'greater_than', value: '99', field_type: 'custom_decimal' } ] }
                                 } ] },
                label: 'If body temperature > 99 farenheit'
              },
              {
                wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_email_to_requester', email_from: helpdesk_email, email_subject: '{{ticket.requester.name}}\'s entry was rejected', email_body: '<p>Hi&nbsp;{{ticket.requester.name}},<br><br></p><p>Your request for entry is rejected.&nbsp;</p><p>Please return when you are in good health.&nbsp;<br><br>Request ref:&nbsp;{{ticket.url}}</p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'ENTRY-REJECT' }
                                                     ]
                        },
                label: 'Rejection email + Close ticket'
              },
              {
                wf_node: 20002,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][3][:section_fields][1][:label]], operator: 'greater_than', value: '37', field_type: 'custom_decimal' } ] }
                                 } ] },
                label: 'If body temperature > 37 celsius'
              },
              {
                wf_node: 40002,
                data: { target: 'ticket', actions: [ { name: 'send_email_to_requester', email_from: helpdesk_email, email_subject: '{{ticket.requester.name}}\'s entry was rejected', email_body: '<p>Hi&nbsp;{{ticket.requester.name}},<br><br></p><p>Your request for entry is rejected.&nbsp;</p><p>Please return when you are in good health.&nbsp;<br><br>Request ref:&nbsp;{{ticket.url}}</p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'ENTRY-REJECT' }
                                                     ]
                        },
                label: 'Rejection email + Close ticket'
              },
              {
                wf_node: 20003,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][2][:label]], operator: 'is', value: 'Yes', field_type: 'custom_dropdown' } ] }
                                 } ] },
                label: 'If there are symptoms'
              },
              {
                wf_node: 40004,
                data: { target: 'ticket', actions: [ { name: 'send_email_to_requester', email_from: helpdesk_email, email_subject: '{{ticket.requester.name}}\'s entry was rejected', email_body: '<p>Hi&nbsp;{{ticket.requester.name}},<br><br></p><p>Your request for entry is rejected.&nbsp;</p><p>Please return when you are in good health.&nbsp;<br><br>Request ref:&nbsp;{{ticket.url}}</p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'ENTRY-REJECT' }
                                                     ]
                        },
                label: 'Rejection email + Close ticket'
              }
            ]
          }
        ]
      },

      {
        name: 'Screening : Exit Office', description: 'Manage employees exit from the workplace premises with workflows to validate their health conditions.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 3, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1' }, 20005 => { c: '2', r: '1' }, 20001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 20002 => { c: '3', r: '2' }, 40002 => { c: '4', r: '2' }, 20003 => { c: '3', r: '3' }, 40003 => { c: '4', r: '3' }, 40004 => { c: '3', r: '4' } },
        events:
        [
          {
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [ { name: 'service_request', value: 'create' } ] },
            flow: { 1 => 20005, 20005 => { 1 => 20001 }, 20001 => { 0 => 20002, 1 => 40001 }, 20002 => { 0 => 20003, 1 => 40002 }, 20003 => { 0 => 40004, 1 => 40003 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20005,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][1][:label]], operator: 'is', value: 'Exit',
                                                                                                   field_type: 'custom_dropdown' } ] } } ] },
                label: 'Requested items includes any screening: entry/exit form'
              },
              {
                wf_node: 20001,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][3][:section_fields][0][:label]], operator: 'greater_than', value: '99', field_type: 'custom_decimal' } ] }
                                 } ] },
                label: 'If body temperature > 99 farenheit'
              },
              {
                wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['0', '-3'], 'rg_list' => [] }, email_subject: 'Health Risk Identified', email_body: '<p>Hi&nbsp;{{ticket.actual_requester.reporting_manager.name}},<br><br>{{ticket.requester.name}} from your team has been identified to be sick while exiting from the office premises. Please alert anyone who has been in contact with them.</p><p><br></p><p>Stay safe.&nbsp;<br><br>Thank you.<br><br>Request ref:&nbsp;{{ticket.url}}<br><br></p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'EXIT-RISK' } ] },
                label: 'Send risk alert to Managers'
              },
              {
                wf_node: 20002,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][3][:section_fields][1][:label]], operator: 'greater_than', value: '37', field_type: 'custom_decimal' } ] }
                                 } ] },
                label: 'If body temperature > 37 celsius'
              },
              {
                wf_node: 40002,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['0', '-3'], 'rg_list' => [] }, email_subject: 'Health Risk Identified', email_body: '<p>Hi&nbsp;{{ticket.actual_requester.reporting_manager.name}},<br><br>{{ticket.requester.name}} from your team has been identified to be sick while exiting from the office premises. Please alert anyone who has been in contact with them.</p><p><br></p><p>Stay safe.&nbsp;<br><br>Thank you.<br><br>Request ref:&nbsp;{{ticket.url}}<br><br></p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'EXIT-RISK' } ] },
                label: 'Send risk alert to Managers'
              },
              {
                wf_node: 20003,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][2][:label]], operator: 'is', value: 'Yes', field_type: 'custom_dropdown' } ] }
                                 } ] },
                label: 'If there are symptoms'
              },
              {
                wf_node: 40003,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => ['0', '-3'], 'rg_list' => [] }, email_subject: 'Health Risk Identified', email_body: '<p>Hi&nbsp;{{ticket.actual_requester.reporting_manager.name}},<br><br>{{ticket.requester.name}} from your team has been identified to be sick while exiting from the office premises. Please alert anyone who has been in contact with them.</p><p><br></p><p>Stay safe.&nbsp;<br><br>Thank you.<br><br>Request ref:&nbsp;{{ticket.url}}<br><br></p>' },
                                                     { name: 'status', value: '5' }, { name: 'add_tag', value: 'EXIT-RISK' } ] },
                label: 'Send risk alert to Managers'
              },
              {
                wf_node: 40004,
                data: { target: 'ticket', actions: [ { name: 'status', value: '5' }, { name: 'add_tag', value: 'EXIT-SAFE' } ] },
                label: 'Set status as closed'
              }
            ]
          }
        ]
      },

      {
        name: 'Validation Check', description: 'This workflow ensures that employees don\'t enter the workplace with expired tickets or incorrect ticket IDs',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 4, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }, 20002 => { c: '2', r: '2' }, 40002 => { c: '3', r: '2' } },
        events: [
          {
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [ { name: 'reply_sent' } ] },
            flow: { 1 => 20001, 20001 => { 1 => 40001, 0 => 20002 }, 20002 => { 1 => 40002 } },
            label: 'Reply is sent',
            nodes: [
              {
                wf_node: 20001,
                data: { all: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][1][:label]], operator: 'is', value: 'Entry',
                                                                                                   field_type: 'custom_dropdown' } ] } },
                               { evaluate_on: 'ticket', name: 'last_interaction', operator: 'contains', value: 'Something doesn\'t add up -' },
                               { evaluate_on: 'ticket', name: 'status', operator: 'is_not', value: '5' }

                               ] },
                label: 'Something doesn\'t add up'
              },
              {
                wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'status', value: '5' }, { name: 'add_tag', value: 'ENTRY-REJECT' },

                                                     ]
                        },
                label: 'Add tag entry-reject'
              },
              {
                wf_node: 20002,
                data: { all: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: catalog_items_id[service_items[0][:name]],
                                 subconditions: { catalog_items_id[service_items[0][:name]] => [ { name: field_labels[service_items[0][:fields][1][:label]], operator: 'is', value: 'Entry',
                                                                                                   field_type: 'custom_dropdown' } ] } },
                               { evaluate_on: 'ticket', name: 'last_interaction', operator: 'contains', value: 'Everything checks out for this Employee' },
                               { evaluate_on: 'ticket', name: 'status', operator: 'is_not', value: '5' }

                               ] },
                label: 'Everything adds up'
              },
              {
                wf_node: 40002,
                data: { target: 'ticket', actions: [ { name: 'send_email_to', email_from: helpdesk_email, email_to: { 'user' => [], 'rg_list' => [] }, email_subject: 'ADMIT OF {{ticket.requester.name}}',
                                                       email_body: '<p><br></p>' }, { name: 'status', value: '5' }, { name: 'add_tag', value: 'ENTRY-ADMIT' },
                                                     ]
                        },
                label: 'Add tag entry-admit'
              }
            ]
          }
        ]
      }

    ]
  end
end
