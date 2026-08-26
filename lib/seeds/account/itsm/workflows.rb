# frozen_string_literal: true

module Seeds
  module Account
    module Itsm
      class Workflows < Seeds::BaseFixture
        def seed
          return unless current_account.workflow_enabled?

          seed_workflows
        end

        private

        def seed_workflows
          ActsAsTenant.current_tenant = current_account

          workflows.each do |workflow|
            ActiveRecord::Base.transaction do
              events = workflow.delete :events
              w = create_workflow(workflow)
              events.each do |event|
                nodes = event.delete :nodes
                e = create_event(event, w.id)
                nodes.each do |node|
                  create_node(node, e.id)
                end
              end
              if workflow[:status] == ::Workflow::STATES[:active] or workflow[:status] == ::Workflow::STATES[:inactive]
                w.status = workflow[:status]
                w.save
                w.main_event&.workflow_activate_dependencies if w.active?
              end
            end
          end
        end

        def workflows
          hardware_id = current_account.ci_types.hardware.id
          workflows = [
            {
              name: 'Service Item Approval/Routing with Custom Objects',
              description: 'Sample workflows that uses the information inside the Service Item Approvals Custom object to route the ticket to appropriate approvers and agent groups.',
              position: 7, module_id: 1,
              additional_config: { 1 => { c: '1', r: '1' }, 60001 => { c: '2', r: '1' }, 20001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }},
              status: ::Workflow::STATES[:inactive], additional_configs: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
              events: [
                {
                  wf_node: 1,
                  data: {performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }] },
                  flow: { 1 => 60001, 60001 => 20001, 20001 => { 1 => 40001 } }, additional_config: nil,
                  label: 'Ticket is raised',
                  nodes: [
                    {
                      label: 'Read from service item approvals',
                      wf_node: 60001,
                      data: { all: [ { name: 'item_name', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' } ],
                              evaluate_on: get_business_object_id, order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1' }
                    },
                    {
                      label: 'Record returned? ',
                      wf_node:20001,
                      data:{ any: [{ evaluate_on: '60001', name: 'approver', parent_type: 'reader', parent_value: '60001',
                                     multilevel_key: 'R1 - Read from service item approvals', operator: 'is_not_empty' }]}
                    },
                    {
                      label: 'Send approval mail to r1 - read from service item approvals.approver ',
                      wf_node: 40001,
                      data:{ target: 'ticket', actions: [
                        { name: 'send_approval_mail', value: 'approver',
                          readers:[{ id: 'R1', node_id: 60001, value: 'approver', name: 'R1.Approver', parent: 'reader' }]},
                        {
                          name: 'set_nested_fields', value: 'category', multilevel_key: 'R1 - Read from service item approvals', rule_type: 'nested_rule',
                          nested_rules: [ { name: 'sub_category', value: '' }, { name: 'item_category', value: '' }],
                          field_type: 'default_category', category_name: 'category', parent_value: 60001, parent_type: 'reader'
                        },
                        { name: 'group_id', value: 'agent_group', parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1' },
                        { name: 'send_email_to_group', readers: [{ node_id: 60001, name: 'R1.Agent Group', value: 'agent_group', id: 'R1', parentID: 'R1', type: 'group'}],
                          email_to: 'agent_group', email_subject: 'Additional Info for Requested Item {{ticket.service_request_item_names}}',
                          email_body: '<p>Hey there,</p><p><br></p><p>If the requested item isn’t in stock you can initiate a purchase order with the designated Vendor. Please find the details below:</p><p><br></p><p>Vendor Info:&nbsp;{{R1.vendor_information}}</p>'
                        }
                      ]}
                    }
                  ]
                }
              ]
            },
            { name: 'Prioritize VIP tickets', description: 'Incidents and service requests from a VIP requester will be assigned a higher priority',
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 1,
              additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '3', r: '1' }, 20002 => { c: '3', r: '2' }, 40001 => { c: '4', r: '1' }, 20004 => { c: '2', r: '1' }, 40002 => { c: '4', r: '2' }},
              events: [{
                wf_node: 1,
                data: { performer: { 'type' => '3'}, events: [{ name: 'ticket_action', value: 'create' }]},
                  flow: { 1 => 20004, 20001 => { 0 => 20002, 1 => 40001 }, 20004 => { 1 => 20001 }, 20002 => { 1 => 40002 }},
                  label: 'New ticket is created',
                  nodes: [
                    {
                      wf_node: 20001,
                      data: { any: [{ evaluate_on: 'ticket', name: 'ticket_type', operator: 'is', value: 'Incident' }]},
                      label: 'If Incident'
                    },
                    {
                      wf_node: 20002,
                      data: { any: [{ evaluate_on: 'ticket', name: 'ticket_type', operator: 'is', value: 'Service Request' }]},
                      label: 'If Service Request'
                    },
                    {
                      wf_node: 40001,
                      data: { target: 'ticket', actions: [{ name: 'priority', value: '3' }]},
                      label: 'Set Priority as High'
                    },
                    {
                      wf_node: 20004,
                      data: { any: [{ evaluate_on: 'requester', name: 'job_title', operator: 'includes_any', value: 'CIO' }]},
                      label: 'If user is a VIP'
                    },
                    { wf_node: 40002,
                      data: { target: 'ticket', actions: [{ name: 'priority', value: '4' }]},
                      label: 'Set Priority as Urgent'
                    }
                  ]
                }
              ]
            },
            { name: "Category-Based Incident Routing", description: "New incidents will be assigned to respective groups based on the category (hardware, software, network, etc.)",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 20003 => {c: "2", r: "3"}, 20004 => {c: "2", r: "4"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 40004 => {c: "3", r: "4"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "incident", value: "create"}]},
                  flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {0 => 20003, 1 => 40002}, 20003 => {0 => 20004, 1 => 40003}, 20004 => {1 => 40004}},
                  label: "Incident is created",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Hardware", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                      label: "Category is Hardware"
                    },
                    { wf_node: 20002,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Software", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                      label: "Category is Software"
                    },
                    { wf_node: 20003,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", field_type: "default_category", value: "Network", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}]}]},
                      label: "Category is Network"
                    },
                    { wf_node: 20004,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Other", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: ""}, {name: "item_category", value: ""}], field_type: "default_category"}]},
                      label: "Any other category"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Hardware Team") }]},
                      label: "Assign to Hardware Team"
                    },
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Software Team") }]},
                      label: "Assign to Software Team"
                    },
                    { wf_node: 40003,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Network Team") }]},
                      label: "Assign to Network Team"
                    },
                    { wf_node: 40004,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Helpdesk Monitoring Team") }]},
                      label: "Assign to Service Desk Monitoring Team"
                    }
                  ]
                }
              ]
            },
            { name: "Approval for Service Requests", description: "All service requests will be sent for approval to the respective reporting managers. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
              status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "service_request", value: "create"}]},
                  flow: {1 => 40001, 40001 => 2},
                  label: "Service request is created",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "send_approval_mail", value: "-3"}]},
                      label: "Send for Reporting Manager approval",
                      additional_config: { type: 1 }
                    }
                  ]
                },
                { wf_node: 2,
                  data: {performer: {"type" => "3"}, events: [{name: "approval_status", from: "--", to: "--"}]},
                  flow: {2 => {2 => 40002, 1 => 40003}},
                  additional_config: { visible: 0, type: 1 },
                  label: "Approval",
                  nodes: [
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your Request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request \#{{ticket.id}} for&nbsp;{{ticket.service_request_item_names}} is rejected and will now be closed</p><p style=\"\"><br></p><p style=\"\">Please check the request details here&nbsp;{{ticket.portal_url}} for more details</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                      label: "Notify Requester and Close ticket"
                    },
                    { wf_node: 40003,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Service Request Fulfillment Team")}]},
                      label: "Assign to Service Request Fulfillment team"
                    }
                  ]
                }
              ]
            },
            { name: "Notify Agent about Child Ticket Updates", description: "When a child ticket is added to a parent ticket, the agent taking care of the parent ticket will be added as a watcher",
              status: ::Workflow::STATES[:inactive], position: 4, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "child_ticket_added"}, {name: "responder_id", from: "--", to: "--"}]},
                  flow: {1 => 40001},
                  label: "When a child ticket is added",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "associated_child_tickets", actions: [{name: "add_watcher", value: "0"}]},
                      label: "Add assigned agent as Watcher"
                    }
                  ]
                }
              ]
            },
            { name: "Assign Ticket to the First Responder", description: "When an agent replies to, or adds a note to an unassigned ticket, it gets assigned to him/her automatically",
              status: ::Workflow::STATES[:inactive], position: 5, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "1"}, events: [{name: "reply_sent"}, {name: "note_type", value: "public"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "Reply or Public note is added by agent",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "responder_id", operator: "is", value: ""}]},
                      label: "If no agent is assigned"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "responder_id", value: "-2"}]},
                      label: "Assign to event performing agent"
                    }
                  ]
                }
              ]
            },
            { name: "Reopen tickets when the requester responds", description: "When a requester replies to a ticket, it will be re-opened",
              status: ::Workflow::STATES[:inactive], position: 6, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "2"}, events: [{name: "reply_sent"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "When requester replies",
                  nodes: [
                    { wf_node: 20001,
                      data: {all: [
                        {evaluate_on: "ticket", name: "status", operator: "includes", value: [::Ticket::TicketField::TicketStatus::RESOLVED.to_s, ::Ticket::TicketField::TicketStatus::CLOSED.to_s]},
                        {evaluate_on: "ticket", name: "freddy_suggestion", operator: "not_a_thanks_note", value: "0"}
                      ]},
                      label: "Status includes closed or resolved"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "status", value: "2"}, {name: "send_email_to_agent", email_to: "0", email_subject: "Ticket re-opened - [\#{{ticket.id}}] {{ticket.subject}}", email_body: "<p style=\"margin-bottom:15px;\"><span style=\"font-size: 14px; font-weight: 400;\">Hi {{ticket.agent.name}},</span><br style=\"margin: 0px;\"><br style=\"margin: 0px;\"><span style=\"font-size: 14px; font-weight: 400;\">Ticket \"\#{{ticket.id}} - {{ticket.subject}}\" has been reopened, please visit {{ticket.url}} to view the ticket.</span><br style=\"margin: 0px;\"><br style=\"margin: 0px;\"><span style=\"font-size: 14px; font-weight: 400;\">Ticket comment</span><br style=\"margin: 0px;\"><span style=\"font-size: 14px; font-weight: 400;\">{{comment.body}}</span></p>\n"}]},
                      label: "Open ticket and notify assigned agent"
                    }
                  ]
                }
              ]
            },
            { name: "Multistage approval", description: "Manages a multistage approval process for a service request. (But, there’s more!)",
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 20003 => {c: "4", r: "2"}, 40004 => {c: "5", r: "2"}, 40005 => {c: "4", r: "3"}, 40006 => {c: "6", r: "2"}, 40007 => {c: "5", r: "3"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "service_request", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                  label: "Service Request is raised",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: get_catalog_item, subconditions: {}}]},
                      label: "Windows laptop requested"
                    },
                    { wf_node: 20002,
                      data: {any: [{evaluate_on: "requester", name: "job_title", operator: "includes_any", value: "CIO"}]},
                      label: "If VIP User"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Service Request Fulfillment Team")}]},
                      label: "Skip approvals and assign to Service Request Fulfillment team"
                    },
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "send_approval_mail", value: "-3"}]},
                      label: "Send for Reporting Manager approval",
                      additional_config: { type: 1 }
                    }
                  ]
                },
                { wf_node: 2,
                  data: {performer: {"type" => "3"}, events: [{name: "approval_status", from: "--", to: "--"}]},
                  flow: {2 => {2 => 40003, 1 => 20003}, 20003 => {1 => 40004, 0 => 40005}, 40004 => 3},
                  label: "Approval",
                  additional_config: { visible: 0, type: 1},
                  nodes: [
                    { wf_node: 40003,
                      data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your Request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request \#{{ticket.id}} for&nbsp;{{ticket.service_request_item_names}} is rejected and will now be closed</p><p style=\"\"><br></p><p style=\"\">Please check the request details here&nbsp;{{ticket.portal_url}} for more details</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}<br></p>\n"}, {name: "status", value: "5"}]},
                      label: "Notify Requester and Close ticket"
                    },
                    { wf_node: 20003,
                      data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: get_catalog_item, subconditions: {get_catalog_item => [{name: "cost", operator: "greater_than", value: "1000", field_type: "cost"}]}}]},
                      label: "If laptop cost > $1000"
                    },
                    { wf_node: 40004,
                      data: {target: "ticket", actions: [{name: "send_approval_mail", value: "0"}]},
                      label: "Send for Department Head approval",
                      additional_config: { type: 1 }
                    },
                    { wf_node: 40005,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Service Request Fulfillment Team")}]},
                      label: "Assign to Service Request Fulfillment team"
                    }
                  ]
                },
                { wf_node: 3,
                  data: {performer: {"type" => "3"}, events: [{name: "approval_status", from: "--", to: "--"}]},
                  flow: {3 => {1 => 40006, 2 => 40007}},
                  label: "Approval",
                  additional_config: { visible: 0, type: 1},
                  nodes: [
                    { wf_node: 40006,
                      data: {target: "ticket", actions: [{name: "group_id", value: get_group("Service Request Fulfillment Team")}]},
                      label: "Assign to Service Request Fulfillment team"
                    },
                    { wf_node: 40007,
                      data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                      label: "Notify requester and Close ticket"
                    }
                  ]
                }
              ]
            },
            { name: "Promote the self service portal", description: "Closes all incidents coming in through email and email users to redirect them to the self service portal",
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "incident", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                  label: "Incident is created",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                      label: "If incident is raised through Email"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "skip_notification"}]},
                      label: "Skip new ticket email notifications"
                    },
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Please use self service portal to create tickets, your email ticket is closed", email_body: "<p>Hi&nbsp;{{ticket.requester.name}}</p><p><br></p><p>Thanks for reaching out to {{service_desk_name}}</p><p><br></p><p>Your ticket raised through email is closed.</p><p><br></p><p>Please use the self service portal <span style=\"color: rgb(0, 0, 255);\">&lt;your self-service portal url here&gt;</span>&nbsp;to resolve your query</p><p><br></p><p>Thanks</p><p style=\"margin-bottom:15px;\">{{service_desk_name}}<br></p>\n"}]},
                      label: "Inform requester about Self Service portal"
                    },
                    { wf_node: 40003,
                      data: {target: "ticket", actions: [{name: "status", value: "5"}]},
                      label: "Close Ticket"
                    }
                  ]
                }
              ]
            },
            # PROBLEM WORKFLOWS
            { name: "Notify agent for high Impact problems", description: "Notify agent when a high impact problem is raised",
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 2, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "itil_action", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "Problem is created",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "problem", name: "impact", operator: "is", value: "3"}]},
                      label: "If impact is high"
                    },
                    { wf_node: 40001,
                      data: {target: "problem", actions: [{name: "send_email_to_agent", email_to: "0", email_subject: "High impact problem \#{{problem.id}} raised ", email_body: "<p>Hi&nbsp;</p><p><br></p><p>A high impact problem \#{{problem.id}} is raised and assigned to you.&nbsp;</p><p>Please check the details here:</p><p>{{problem.url}}<br></p><p><br></p><p>{{service_desk_name}}<br></p><p><br></p>\n"}]},
                      label: "Notify agent"
                    }
                  ]
                }
              ]
            },
            { name: "Close all the associated tickets", description: "When a Problem is closed, it will close all the associated tickets.",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 2, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "status", from: "--", to: "3"}]},
                  flow: {1 => 40001},
                  label: "Problem is Closed",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "associated_tickets", actions: [{name: "status", value: "5"}]},
                      label: "Close associated tickets"
                    }
                  ]
                }
              ]
            },
            # CHANGE WORKFLOWS
            { name: "Close all the associated problems", description: "When a Change is closed,  close all the associated problems.",
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 3, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "status", from: "--", to: "6"}]},
                  flow: {1 => 40001},
                  label: "Change is closed",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "associated_problems", actions: [{name: "status", value: "3"}]},
                      label: "Close associated problems"
                    }
                  ]
                }
              ]
            },
            { name: "CAB Approval for Major change requests", description: "Manage CAB approvals for Major change requests",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 3, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "3", r: "2"}, 40004 => {c: "4", r: "2"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "status", from: "--", to: "2"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 2},
                  label: "Change request is moved to planning stage",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "change", name: "change_type", operator: "is", value: "3"}]},
                      label: "If Major change"
                    },
                    { wf_node: 40001,
                      data: {target: "change", actions: [{name: "send_approval_mail", value: get_cab }, {name: "status", value: "3"}]},
                      label: "Send approval mail to change planning board",
                      additional_config: { type: 1 }
                    }
                  ]
                },
                { wf_node: 2,
                  data: {events: [{name: "approval_status", from: "--", to: "--"}]},
                  flow: {2 => {1 => 40002, 2 => 40003}, 40003 => 40004},
                  label: "Approval",
                  additional_config: { visible: 0, type: 1 },
                  nodes: [
                    { wf_node: 40002,
                      data: {target: "change", actions: [{name: "status", value: "4"}]},
                      label: "Set status as pending release"
                    },
                    { wf_node: 40004,
                      data: {target: "change", actions: [{name: "status", value: "6"}]},
                      label: "Close Change"
                    },
                    { wf_node: 40003,
                      data: {target: "change", actions: [{name: "itil_email_to_requester", email_subject: "Your request for change \#{{change.id}} is rejected", email_body: "<p>Hi&nbsp;{{change.requester.name}}</p><p><br></p><p>Your request for {{change.type}} change \#{{change.id}} with the following details is rejected</p><p><br></p><p>Subject:&nbsp;{{change.subject}}</p><p>Description:&nbsp;{{change.description}}</p><p><br></p><p>The Cha<span style=\"\">nge request will now be closed</span></p><p><br></p><p>{{service_desk_name}}<br></p>\n"}]},
                      label: "Send email to requester"
                    }
                  ]
                }
              ]
            },
            # RELEASE WORKFLOWS
            { name: "Notify release group when Emergency release request is raised", description: "When an emergency release request is raised, notify the release group",
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 4, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "itil_action", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "Release request is raised",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "release", name: "release_type", operator: "is", value: "4"}]},
                      label: "If emergency release request"
                    },
                    { wf_node: 40001,
                      data: {target: "release", actions: [{name: "send_email_to_group", email_to: get_group("Release Team"), email_subject: "An emergency release request \#{{release.id}} created", email_body: "<p>Hi</p><p><br></p><p>An emergency release request \#{{release.id}} is raised by&nbsp;{{release.requester.name}}&nbsp;</p><p><br></p><p>Here are the details:</p><p>Subject:&nbsp;{{release.subject}}</p><p>Description:&nbsp;{{release.description}}</p><p><br></p><p>please find more details here:</p><p>{{release.url}}</p><p><br></p><p>{{service_desk_name}}<br></p>\n"}]},
                      label: "Send email to group"
                    }
                  ]
                }
              ]
            },
            { name: "Close all the associated changes", description: "When a Release is complete, close all the associated changes.",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 4, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {events: [{name: "status", from: "--", to: "5"}]},
                  flow: {1 => 40001},
                  label: "Release is complete",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "associated_changes", actions: [{name: "status", value: "6"}]},
                      label: "Set status as closed"
                    }
                  ]
                }
              ]
            },
            # ASSET WORKFLOWS
            {
              name: 'Notify User about Asset Assignment', description: 'When an asset is assigned to a user, he/she gets automatically notified.',
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 5, additional_config: {asset_type_id: hardware_id, 1 => {c:'1', r:'1'}, 40001 => {c:'2', r:'1'}},
              events: [
                { wf_node: 1,
                  data: {events:[{name:"asset_state_#{hardware_id}", from:'4', to:'1'}]}, # 4 and 1 denotes In Stock and In Use states respectively
                  flow: {1 => 40001},
                  label: 'Asset state is updated from in stock to in use ',
                  nodes: [
                    { wf_node: 40001,
                      data: {target: 'asset', actions:[{name:'itil_email_to_requester', email_subject: 'Asset assigned to you', email_body: '<p>Hi&nbsp;{{asset.used_by_name}},</p><p><br></p><p>{{asset.name}} has been assigned to you.<br></p><p><br></p><p>{{service_desk_name}}<br></p>'}]},
                      label: 'Send email to used by'
                    }
                  ]
                }
              ]
            },
            {
              name: 'Asset Recovery Process', description: 'When an asset is returned by a user, automatically set status to In Stock.',
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 5, additional_config: {asset_type_id: hardware_id, 1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c:'3', r:'1'}},
              events: [
                { wf_node: 1,
                  data: {events:[{name:'asset_action', value:'update'}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: 'Asset is updated ',
                  nodes: [
                    {
                      wf_node: 20001,
                      data: {any:[{evaluate_on:'asset', name:'user_id', operator:'is', value:''}]},
                      label: 'Used by is none '
                    },
                    { wf_node: 40001,
                      data: {target: 'asset', actions:[{name:"asset_state_#{hardware_id}", value:'4', field_type:'custom_dropdown', setter:'custom_field'}]}, # value 4 denotes asset state In Stock
                      label: 'Set asset state as in stock '
                    }
                  ]
                }
              ]
            },
            # TASK WORKFLOWS
            {
              name: 'Reopen Tickets if Tasks are reopened', description: 'When a task is reopened, automatically parent Ticket will be reopened.',
              status: ::Workflow::STATES[:inactive], position: nil, module_id: ::Workflow::WF_MODULES_LIST['ittask'], additional_config: {task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c:'3', r:'1'}},
              events: [
                { wf_node: 1,
                  data: {events:[{name:'status', from:'3', to:'1'}]}, # 3 - completed, 1 - Open
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: 'Task status is changed from Completed to Open',
                  nodes: [
                    {
                      wf_node: 20001,
                      data: {any:[{evaluate_on:'ticket', name:'status', operator:'is', value: '4'}]}, # 4 - Resolved
                      label: "Ticket status is Resolved"
                    },
                    { wf_node: 40001,
                      data: {target: 'parent_ticket', actions:[{name:"status", value:'2'}, {name:"send_email_to_agent", email_to:'0', email_subject: 'Ticket #{{ticket.id}} - Reopened', email_body: '<p>Hi {{ticket.agent.name}},</p><p>Ticket "#{{ticket.id}} - {{ticket.subject}}" has been reopened as a Task has been reopened, please visit {{ticket.url}} to view the ticket.</p>'}]},
                      label: 'Set status as Open and Send email to Ticket\'s Assigned agent'
                    }
                  ]
                }
              ]
            },
            {
              name: 'Sequential Tasks for fulfilling Service Request', description: 'A sample sequential Task Workflow. Edit / Clone this workflow',
              status: ::Workflow::STATES[:inactive], position: nil, module_id: ::Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 20003 => {c: "3", r: "2"}, 20004 => {c: "3", r: "3"}, 40002 => {c: "4", r: "2"}, 40003 => {c: "4", r: "3"}, 20005 => {c: "3", r: "4"}, 40004 => {c: "4", r: "4"}},
              events: [
                { wf_node: 1,
                  data: {events:[{name:'status', from:'--', to:'3'}]}, # 3 - completed
                  flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 20003}, 20003 => {0 => 20004, 1 => 40002}, 20004 => {1 => 40003, 0 => 20005}, 20005 => {1 => 40004}},
                  label: 'Task Status is changed from Any status to Completed ',
                  nodes: [
                    {
                      wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", parent_value: "", operator: "includes_any", value: [get_catalog_item], subconditions: {}}]},
                      label: 'Service Request - Requested items includes Windows Laptop'
                    },
                    {
                      wf_node: 20002,
                      data: {any: [{evaluate_on: "task", name: "title", parent_value: "", operator: "contains", value: "Laptop procurement"}]},
                      label: 'Task title contains "Laptop procurement"'
                    },
                    { wf_node: 40001,
                      data: {target: "parent_ticket", actions: [{name: "add_task", title: "Install Operating System and drivers", note: '', group_belongs: '', assign_to: '', due_in: "86400", notify_before: "3600", add_task0: "Install Operating System and drivers", identity: "add_task0"}]},
                      label: 'Add Task "Install Operating System and drivers"'
                    },
                    {
                      wf_node: 20003,
                      data: {any: [{evaluate_on: "task", name: "title", parent_value: '', operator: "contains", value: "Install Operating System and drivers"}]},
                      label: 'Task title contains "Install Operating System and drivers"'
                    },
                    { wf_node: 40002,
                      data: {target: "parent_ticket", actions: [{name: "add_task", title: "Install role-specific Software applications", note: '', group_belongs: '', assign_to: '', due_in: "86400", notify_before: "3600", add_task0: "Install role-specific Software applications", identity: "add_task0"}]},
                      label: 'Add Task "Install role-specific Software applications"'
                    },
                    {
                      wf_node: 20004,
                      data: {any: [{evaluate_on: "task", name: "title", parent_value: '', operator: "contains", value: "Install role-specific Software applications"}]},
                      label: 'Task title contains "Install role-specific Software applications"'
                    },
                    { wf_node: 40003,
                      data: {target: "parent_ticket", actions: [{name: "add_task", title: "Compliance and Security review", note: '', group_belongs: '', assign_to: '', due_in: "86400", notify_before: "3600", add_task0: "Compliance and Security review", identity: "add_task0"}]},
                      label: 'Add Task "Compliance and Security review"'
                    },
                    {
                      wf_node: 20005,
                      data: {any: [{evaluate_on: "task", name: "title", parent_value: '', operator: "contains", value: "Compliance and Security review"}]},
                      label: 'Task title contains "Compliance and Security review"'
                    },
                    { wf_node: 40004,
                      data: {target: "parent_ticket", actions: [{name: "status", value: "4"}, {name: "send_email_to_requester", email_subject: '', email_body: '<p>Hi {{ticket.requester.name}},</p><p>Your laptop is ready for pick up from the IT Wing.</p>'}]},
                      label: 'Set status as Resolved and Send email to Ticket Requester'
                    }
                  ]
                }
              ]
            },
            #  Devops Auto Approval Workflow
            {
              name: 'Approval Checks for DevOps Change',
              description: 'Automatically approve the Change request for deployment if all Work Item and Pull Request criteria are met',
              status: ::Workflow::STATES[:inactive], position: 3, module_id: ::Workflow::WF_MODULES_LIST['change'],
              additional_config: { ::Workflow::Constants::EVENT_NODES_SEQUENCE_NUMBER.first => { c: '1', r: '1'},
                                   ::Workflow::Constants::CONDITION_NODES_SEQUENCE_NUMBER.first => { c: '2' , r: '1' },
                                   ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER.first => { c: '3', r: '1'},
                                    ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[1] => { c: '2', r: '2'},
                                   ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[2] => { c: '4', r: '1'} },
              events: [
                {
                  wf_node: ::Workflow::Constants::EVENT_NODES_SEQUENCE_NUMBER.first,
                  data: { events: [{ name: 'status', from: '--', to: Itil::ChangeConstants::APPROVAL.to_s }] },
                  flow: { ::Workflow::Constants::EVENT_NODES_SEQUENCE_NUMBER.first => ::Workflow::Constants::CONDITION_NODES_SEQUENCE_NUMBER.first,
                          ::Workflow::Constants::CONDITION_NODES_SEQUENCE_NUMBER.first => { 1 => ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER.first,
                                                                          0 => ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[1] },
                          ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER.first => ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[2] },
                  label: 'Status is changed from any status to awaiting approval',
                  nodes: [
                    {
                      wf_node: ::Workflow::Constants::CONDITION_NODES_SEQUENCE_NUMBER.first,
                      data: { all: [ { evaluate_on: 'work_item', name: 'wk_status', parent_value: '',
                                       multilevel_key: 'Work Item Fields', multilevel_label: 'Work Item Fields.Status',
                                       operator: 'is', value: 'Resolved', aggregate_condition: '1' },
                                     { evaluate_on: 'pull_request', name: 'pr_status', parent_value: '',
                                       multilevel_key: 'Pull Request Fields', multilevel_label: 'Pull Request Fields.Status',
                                       operator: 'is', value: 'completed', aggregate_condition: '1'},
                                     { evaluate_on: 'pull_request', name: 'ci_check_status', parent_value: '',
                                       multilevel_key: 'Pull Request Fields', multilevel_label: 'Pull Request Fields.CI Check Status',
                                       operator: 'is', value: '1', aggregate_condition: '1'} ]},
                      label: 'Work item fields.status is resolved for all work items'
                    },
                    {
                      wf_node: ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER.first,
                      data: { target: 'change', actions: [{ name: 'approval_status', value: '1'}, { name: 'add_note',
                                                                                                    private_add_note: 'true',
                                                                                                    body_html_add_note1:
                                                                                                      '<p><br></p>All approval checks satisfied.. Marked as Approved',
                                                                                                    private_add_note1: 'true',
                                                                                                    identity: 'add_note1' }]},
                      label: 'Set approval status as approved'
                    },
                    {
                      wf_node: ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[1],
                      data: { target: 'change', actions: [{ name: 'approval_status', value: '2'}, { name: 'add_note',
                                                                                                    private_add_note: 'true',
                                                                                                    body_html_add_note1:
                                                                                                      '<p><br></p>The Change did not meet the necessary criteria for approval. Hence, this Change has been automatically rejected.',
                                                                                                    private_add_note1: 'true',
                                                                                                    identity: 'add_note1' }]},
                      label: 'Set approval status as rejected'
                    },
                    {
                      wf_node: ::Workflow::Constants::ACTION_NODES_SEQUENCE_NUMBER[2],
                      data: { target: 'change', actions: [{ name: 'status', value: Itil::ChangeConstants::PENDING_RELEASE.to_s}]},
                      label: 'Set status as pending release'
                    }
                  ]
                }
              ]
            }
          ]
          #  Impacted Services Workflow
          workflows << {
              name: 'Send Approval mail to Owners of Impacted Services', description: "When a Change moves from 'Planning' to 'Awaiting Approval', send an approval mail to the owners of impacted Services", status: ::Workflow::STATES[:inactive], position: nil, module_id: ::Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
              events: [
                {
                  wf_node: 1,
                  data: { events: [{ name: 'status', from: Itil::ChangeConstants::PLANNING.to_s, to: Itil::ChangeConstants::APPROVAL.to_s }] },
                  flow: { 1 => 40001 },
                  label: 'Status is changed from Planning to Awaiting Approval ',
                  nodes: [
                    { wf_node: 40001,
                      data: { target: 'change', actions: [{ name: 'send_approval_mail', value: { 'user_data' => Va::Action::IMPACTED_SERVICES_OWNERS.to_s }, approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone] }] },
                      label: 'Send approval mail to Owners of impacted services'
                    }
                  ]
                }
              ]
            } unless current_account.itam_powered_from_device42?
          workflows
        end

        def create_workflow(args)
          workflow = ::Workflow::WfBase.seed(:account_id, :name) do |s|
            s.account_id = current_account.id
            s.name = args[:name]
            s.description = args[:description]
            s.status = args[:status]
            s.position = args[:position]
            s.module_id = args[:module_id]
            s.additional_config = args[:additional_config]
          end
          workflow.reload
          workflow
        end

        def create_event(args, workflow_id)
          workflow_event = ::Workflow::WorkflowEvent.seed(:account_id, :wf_node, :workflow_id) do |s|
            s.account_id = current_account.id
            s.workflow_id = workflow_id
            s.wf_node = args[:wf_node]
            s.data = args[:data]
            s.flow = args[:flow]
            s.label = args[:label]
            s.additional_config = args[:additional_config]
          end
          workflow_event.reload
          workflow_event
        end

        def create_node(args, event_id)
          workflow_node = ::Workflow::WorkflowNode.seed(:account_id, :wf_node, :wf_event_id) do |s|
            s.account_id = current_account.id
            s.wf_event_id = event_id
            s.label = args[:label]
            s.wf_node = args[:wf_node]
            s.data = args[:data]
            s.additional_config = args[:additional_config]
          end
          workflow_node.reload
          workflow_node
        end

        def get_group(group_name)
          current_account.groups.find_or_create_by(name: group_name).try(:id).to_s
        end

        def get_cab
          cab = current_account.cabs.find_by(name: "Change Planning")
          cab_agent = cab.agents.first if cab.present?
          { cab.try(:id).to_s => [cab_agent.try(:id).to_s] }
        end

        def get_catalog_item
          current_account.catalog_items.find_by(name: "Windows Laptop").try(:id).to_s
        end

        def get_business_object_id
          current_account.business_objects.find_by(title: 'Service Item Approvals')&.id
        end
      end
    end
  end
end
