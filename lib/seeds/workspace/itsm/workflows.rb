# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class Workflows < Seeds::BaseFixture
        def seed
          return unless current_account.workflow_enabled? && !current_workspace.try(:cloned_workspace?)

          seed_workspace_workflows
        end

        private

        def seed_workspace_workflows
          ActsAsTenant.current_tenant = current_account

          safe_send("#{template_type}_workflows").compact.each do |workflow|
            begin
              w = nil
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
              end
              # dummy save of active workflows to push workflow_update event as hypertrail is configured only for workflow_update
              if workflow[:status] == ::Workflow::STATES[:active]
                w = current_account.workflows.find(w.id)
                w.status = workflow[:status]
                w.save
              end
            rescue => e
              w&.destroy!
              error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
              Rails.logger.error("Error seeding the workflow fixtures: \n#{error_msg}")
              Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Error occurred while creating workflows Exception: #{e.class} Exception Message: #{e.message}- backtrace- #{e.backtrace}") }
              next
            end
          end
        end

        def create_workflow(args)
          workflow = ::Workflow::WfBase.seed(:account_id, :name, :workspace_id) do |s|
            s.account_id = current_account.id
            s.name = args[:name]
            s.description = args[:description]
            s.status = args[:status]
            s.position = args[:position]
            s.module_id = args[:module_id]
            s.additional_config = args[:additional_config]
            s.workspace_id = workspace_id
            s.workflow_type = args[:workflow_type]
            add_activation_info(s, args)
          end
          workflow.reload
          workflow
        end

        def add_activation_info(obj, args)
          case args[:status]
          when ::Workflow::STATES[:active]
            obj.activated_by = ::User.current.id
            obj.activated_at = Time.zone.now
          when ::Workflow::STATES[:inactive]
            obj.deactivated_by = ::User.current.id
            obj.deactivated_at = Time.zone.now
          end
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
            s.workspace_id = workspace_id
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

        def it_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Windows Laptop', 'Adobe Premiere Pro CC'] ).pluck(:name, :id).to_h
          group_names = current_workspace.groups.where(name: ["Service Desk Monitoring Team", "Network Team", "Software Team", "Hardware Team", "Service Request Fulfillment Team", "#{common_ws_name_id} - Service Desk Monitoring Team", "#{common_ws_name_id} - Network Team", "#{common_ws_name_id} - Software Team", "#{common_ws_name_id} - Hardware Team", "#{common_ws_name_id} - Service Request Fulfillment Team" ]).pluck(:name, :id).to_h
          ticket_workflow = [
          { name: "Prioritize VIP tickets", description: "Tickets from a VIP requester will be assigned a higher priority",
            status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "3", r: "1"}, 20002 => {c: "3", r: "2"}, 40001 => {c: "4", r: "1"}, 20004 => {c: "2", r: "1"}, 40002 => {c: "4", r: "2"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20004, 20001 => {0 => 20002, 1 => 40001}, 20004 => {1 => 20001}, 20002 => {1 => 40002}},
                label: "New ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "ticket_type", operator: "is", value: "Incident"}]},
                    label: "If Incident"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "ticket", name: "ticket_type", operator: "is", value: "Service Request"}]},
                    label: "If Service Request"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                    label: "Set Priority as High"
                  },
                  { wf_node: 20004,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If user is a VIP"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "priority", value: "4"}]},
                    label: "Set Priority as Urgent"
                  }
                ]
              }
            ]
          },
          { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category (hardware, software, network, etc.)",
            status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 20003 => {c: "2", r: "3"}, 20004 => {c: "2", r: "4"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 40004 => {c: "3", r: "4"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {0 => 20003, 1 => 40002}, 20003 => {0 => 20004, 1 => 40003}, 20004 => {1 => 40004}},
                label: "Ticket is created",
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Hardware Team") }]},
                    label: "Assign to Hardware Team"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Software Team") }]},
                    label: "Assign to Software Team"
                  },
                  { wf_node: 40003,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Network Team") }]},
                    label: "Assign to Network Team"
                  },
                  { wf_node: 40004,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Service Desk Monitoring Team") }]},
                    label: "Assign to Service Desk Monitoring Team"
                  }
                ]
              }
            ]
          },
          { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
            status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: catalog_items['Adobe Premiere Pro CC'].to_s}]},
                flow: {1 => 40001, 40001 => 2},
                label: "Requested Item is 'Adobe Premiere Pro CC'",
                nodes: [
                  { wf_node: 40001,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Service Request Fulfillment Team") }]},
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
          { name: "Multistage Approval", description: "Manages a multistage approval process for a requested item",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 20003 => {c: "4", r: "2"}, 40004 => {c: "5", r: "2"}, 40005 => {c: "4", r: "3"}, 40006 => {c: "6", r: "2"}, 40007 => {c: "5", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: "Ticket is raised",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Windows Laptop'].to_s], subconditions: {}}]},
                    label: "Windows laptop requested"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If VIP User"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Service Request Fulfillment Team") }]},
                    label: "Skip approvals and assign to Service Request Fulfillment team"
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: [catalog_items['Windows Laptop'].to_s], subconditions: {catalog_items['Windows Laptop'].to_s => [{name: "cost", operator: "greater_than", value: "1000", field_type: "cost"}]}}]},
                    label: "If laptop cost > $1000"
                  },
                  { wf_node: 40004,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '0' }, :const_value)]},
                    label: "Send for Department Head approval",
                    additional_config: { type: 1 }
                  },
                  { wf_node: 40005,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Service Request Fulfillment Team") }]},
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(group_names, "Service Request Fulfillment Team") }]},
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
          { name: "Promote the self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'}, 40002 => {c: '4', r: '1'}, 40003 => {c: '5', r: '1'}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                    label: "If ticket is raised through Email"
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
          { name: "Service Item Approval/Routing with Custom Objects",
            description: 'Sample workflow that uses the information inside the Service Item Approvals Custom object to route the ticket to appropriate approvers and agent groups.',
            position: 7, module_id: 1,
            additional_config: { 1 => {c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'}},
            status: ::Workflow::STATES[:inactive], additional_configs: { 1 => { c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'} },
            events: [
                {
                    wf_node: 1,
                    data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}] },
                    flow: {1 => 60001, 60001 => 20001, 20001 => {1 => 40001}}, additional_config: nil,
                    label: 'Ticket is raised',
                    nodes: [
                        {
                            label: 'Read from service item approvals',
                            wf_node: 60001,
                            data: { all: [ { name: 'item_name', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' } ],
                            evaluate_on: get_business_object_id, order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'}
                        },
                        {
                            label: 'Record returned? ',
                            wf_node:20001,
                            data:{ any: [{ evaluate_on:'60001', name:'approver', parent_type:'reader', parent_value:'60001',
                                           multilevel_key:'R1 - Read from service item approvals', operator:'is_not_empty'}]}
                        },
                        {
                            label:'Send approval mail to r1 - read from service item approvals.approver ',
                            wf_node:40001,
                            data:{ target:'ticket', proceed_when: 1, actions:[
                                get_send_approval({ name: 'send_approval_mail', value: 'approver',
                                  readers:[{ 'id': 'R1', 'node_id': 60001, 'value': 'approver', 'name': 'R1.Approver', 'parent': 'reader' }] }, :readers),
                                {
                                  name: 'set_nested_fields', value: 'category', multilevel_key: 'R1 - Read from service item approvals', rule_type: 'nested_rule',
                                  nested_rules: [ { name: 'sub_category', value: ''}, { name: 'item_category', value: '' }],
                                  field_type: 'default_category', category_name: 'category', parent_value: 60001, parent_type: 'reader'
                                },
                                { name:'group_id', value:'agent_group', parent_type:'reader', parent_value:'60001', multilevel_key:'R1'},
                                { name:'send_email_to_group', readers:[{'node_id' => 60001, 'name' => 'R1.Agent Group', 'value' => 'agent_group', 'id' => 'R1', 'parentID' => 'R1', 'type' => 'group'}],
                                  email_to:'agent_group', email_subject:'Additional Info for Requested Item {{ticket.service_request_item_names}}', email_body: '<p>Hey there,</p><p><br></p><p>If the requested item isn’t in stock you can initiate a purchase order with the designated Vendor. Please find the details below:</p><p><br></p><p>Vendor Info:&nbsp;{{R1.vendor_information}}</p>'}
                            ]}
                        }
                    ]
                }
              ]
            }
          ]

          ticket_workflow.push(*pcr_workflows)
          ticket_workflow.push(task_workflow)
          ticket_workflow.push(*asset_workflow)
          ticket_workflow.push(*ticket_scheduled_workflow_onboarding)
          ticket_workflow.push(*asset_scheduled_workflows)
          ticket_workflow
        end

        def hr_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Financial Assistance', 'Tuition Reimbursement'] ).pluck(:name, :id).to_h
          group_names = ["Benefits and Compensation Team", "Employee Relations Team", "Employee Onboarding and Offboarding Team", "#{common_ws_name_id} - Benefits and Compensation Team", "#{common_ws_name_id} - Employee Relations Team", "#{common_ws_name_id} - Employee Onboarding and Offboarding Team"]
          groups = current_workspace.groups.where(name: group_names).pluck(:name, :id).to_h
          ticket_workflow = [
            { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                  flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {1 => 40002}},
                  label: "Ticket is created",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Employee Benefits", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                      label: "Category is Employee Benefits"
                    },
                    { wf_node: 20002,
                      data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Employee Relations", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                      label: "Category is Employee Relations"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Benefits and Compensation Team") }]},
                      label: "Assign to Benefits and Compensation Team"
                    },
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Employee Relations Team") }]},
                      label: "Assign to Employee Relations Team"
                    }
                  ]
                }
              ]
            },
            { name: "Prioritize VIP tickets", description: "Ticket from a VIP requester will be assigned a higher priority",
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20004 => {c: "2", r: "1"}, 40002 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                  flow: {1 => 20004, 20004 => {1 => 40002}},
                  label: "New ticket is created",
                  nodes: [
                    { wf_node: 20004,
                      data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                      label: "If user is a VIP"
                    },
                    { wf_node: 40002,
                      data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                      label: "Set Priority as High"
                    }
                  ]
                }
              ]
            },
            { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
              status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: catalog_items['Tuition Reimbursement'].to_s}]},
                  flow: {1 => 40001, 40001 => 2},
                  label: "Requested Item is 'Tuition Reimbursement'",
                  nodes: [
                    { wf_node: 40001,
                      data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                      data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Benefits and Compensation Team") }]},
                      label: "Assign to Benefits and Compensation Team"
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
            { name: "Multiple Stage Approval", description: "Manages a multistage approval process for a requested item.",
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40002 => {c: "3", r: "1"}, 40003 => {c: "3", r: "2"}, 20003 => {c: "4", r: "1"}, 40004 => {c: "5", r: "1"}, 40005 => {c: "4", r: "2"}, 40006 => {c: "6", r: "1"}, 40007 => {c: "5", r: "2"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 40002}, 40002 => 2},
                  label: "Ticket is Raised",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Financial Assistance'].to_s], subconditions: {}}]},
                      label: "Financial Assistance requested"
                    },
                    { wf_node: 40002,
                      data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                      data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: [catalog_items['Financial Assistance'].to_s], subconditions: {catalog_items['Financial Assistance'].to_s => [{name: "cf_loan_amount_required_#{current_account.id}", operator: "greater_than", value: "5000", field_type: "custom_number"}]}}]},
                      label: "If financial assistance > $5000"
                    },
                    { wf_node: 40004,
                      data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: current_account.users.find_by(email: 'andrea@freshservice.com')&.id.to_s || '0' }, :const_value)]},
                      label: "Send for HR manager approval",
                      additional_config: { type: 1 }
                    },
                    { wf_node: 40005,
                      data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Benefits and Compensation Team") }]},
                      label: "Assign to Benefits and Compensation Team"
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
                      data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Benefits and Compensation Team") }]},
                      label: "Assign to Benefits and Compensation Team"
                    },
                    { wf_node: 40007,
                      data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                      label: "Notify requester and Close ticket"
                    }
                  ]
                }
              ]
            },
            { name: "Promote the self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
              status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                  label: "Ticket is created",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                      label: "If ticket is raised through Email"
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
          ]

          ticket_workflow.push(reader_workflow)
          ticket_workflow.push(task_workflow)
          ticket_workflow.push(*ticket_scheduled_workflow_offboarding)
          ticket_workflow
        end

        def finance_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Corporate Credit Card', 'Advance Cash Request'] ).pluck(:name, :id).to_h
          group_names = ["Payroll Team", "Accounts Payable Team", "Accounts Receivable Team", "#{common_ws_name_id} - Payroll Team", "#{common_ws_name_id} - Accounts Payable Team", "#{common_ws_name_id} - Accounts Receivable Team"]
          groups = current_workspace.groups.where(name: group_names).pluck(:name, :id).to_h
          ticket_workflow = [
            { name: "Prioritize VIP tickets", description: "Ticket from a VIP requester will be assigned a higher priority",
            status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20004 => {c: "2", r: "1"}, 40002 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20004, 20004 => {1 => 40002}},
                label: "New ticket is created",
                nodes: [
                  { wf_node: 20004,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If user is a VIP"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                    label: "Set Priority as High"
                  }
                ]
              }
            ]
          },
          { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category",
            status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 20003 => {c: "2", r: "3"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => { 0 => 20003, 1 => 40002}, 20003 => { 1 => 40003}},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Payroll", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Payroll"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Vendor Payment", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Vendor Payment"
                  },
                  { wf_node: 20003,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Customer Payment", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Customer Payment"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Payroll Team") }]},
                    label: "Assign to Payroll Team"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Payable Team") }]},
                    label: "Assign to Accounts Payable Team"
                  },
                  { wf_node: 40003,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Receivable Team") }]},
                    label: "Assign to Accounts Receivable Team"
                  }
                ]
              }
            ]
          },
          { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
            status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: [catalog_items['Corporate Credit Card'].to_s]}]},
                flow: {1 => 40001, 40001 => 2},
                label: "Requested Item is 'Corporate Credit Card'",
                nodes: [
                  { wf_node: 40001,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Payable Team") }]},
                    label: "Assign to Accounts Payable Team"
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
          { name: "Multiple Stage Approval", description: "Manages a multistage approval process for a requested item",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 20003 => {c: "4", r: "2"}, 40004 => {c: "5", r: "2"}, 40005 => {c: "4", r: "3"}, 40006 => {c: "6", r: "2"}, 40007 => {c: "5", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: "Ticket is Raised",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Advance Cash Request'].to_s], subconditions: {}}]},
                    label: "Advance Cash Request requested"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If VIP User"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Payable Team") }]},
                    label: "Skip approvals and assign to Accounts Payable Team"
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: [catalog_items['Advance Cash Request'].to_s], subconditions: {catalog_items['Advance Cash Request'].to_s => [{name: "cf_amount_required_#{current_account.id}", operator: "greater_than", value: "1000", field_type: "custom_text"}]}}]},
                    label: "Amount required > $1000"
                  },
                  { wf_node: 40004,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: current_account.users.find_by(email: 'andrea@freshservice.com')&.id.to_s || '0' }, :const_value)]},
                    label: "Send for Finance manager approval",
                    additional_config: { type: 1 }
                  },
                  { wf_node: 40005,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Payable Team") }]},
                    label: "Assign to Accounts Payable Team"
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Accounts Payable Team") }]},
                    label: "Assign to Accounts Payable Team"
                  },
                  { wf_node: 40007,
                    data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                    label: "Notify requester and Close ticket"
                  }
                ]
              }
            ]
          },
          { name: "Promote the self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                    label: "If ticket is raised through Email"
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
          }]

          ticket_workflow.push(reader_workflow)
          ticket_workflow.push(task_workflow)
          ticket_workflow
        end

        def legal_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Service Order Form/Change Order Form Review (Customer)', 'Non-Disclosure Agreement Review (Customer)'] ).pluck(:name, :id).to_h
          group_names = ["Customer Legal Documents Review Team", "Vendor Legal Documents Review Team", "#{common_ws_name_id} - Customer Legal Documents Review Team", "#{common_ws_name_id} - Vendor Legal Documents Review Team"]
          groups = current_workspace.groups.where(name: group_names).pluck(:name, :id).to_h
          ticket_workflow = [
            { name: "Prioritize VIP tickets", description: "Ticket from a VIP requester will be assigned a higher priority",
              status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "3", r: "1"}, 20004 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                  flow: {1 => 20004, 20004 => {1 => 40001}},
                  label: "New ticket is created",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                      label: "Set Priority as High"
                    },
                    { wf_node: 20004,
                      data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                      label: "If user is a VIP"
                    }
                  ]
                }
              ]
            },
          { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category",
            status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {1 => 40002}},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Legal Review - Customer Documents", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Legal Document Review > Customer"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Legal Review - Vendor Documents", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Legal Document Review > Vendor"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Customer Legal Documents Review Team") }]},
                    label: "Customer Legal Documents Review Team"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Vendor Legal Documents Review Team") }]},
                    label: "Vendor Legal Documents Review Team"
                  }
                ]
              }
            ]
          },
          { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
            status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}, },
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: catalog_items['Service Order Form/Change Order Form Review (Customer)'].to_s}]},
                flow: {1 => 40001, 40001 => 2},
                label: "Requested item Service Order Form/Change Order Form Review (Customer)",
                nodes: [
                  { wf_node: 40001,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Customer Legal Documents Review Team") }]},
                    label: "Assign to Customer Legal Documents Review Team"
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
          { name: "Multiple Stage Approval", description: "Manages a multistage approval process for a requested item.",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 20003 => {c: "4", r: "2"}, 40004 => {c: "5", r: "2"}, 40005 => {c: "4", r: "3"}, 40006 => {c: "6", r: "2"}, 40007 => {c: "5", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: "Ticket is Raised",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Non-Disclosure Agreement Review (Customer)'].to_s], subconditions: {}}]},
                    label: "NDA Review (Customer)"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If VIP User"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value:  common_groups_with_ws_name(groups, "Customer Legal Documents Review Team") }]},
                    label: "Skip approvals and assign to Customer Legal Documents Review Team"
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: [catalog_items['Non-Disclosure Agreement Review (Customer)'].to_s], subconditions: {catalog_items['Non-Disclosure Agreement Review (Customer)'].to_s => [{name: "cf_prospective_deal_value_#{current_account.id}", operator: "greater_than", value: "10000", field_type: "custom_number"}]}}]},
                    label: "If Prospectivve deal value cost > $10000"
                  },
                  { wf_node: 40004,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: current_account.users.find_by(email: 'andrea@freshservice.com')&.id.to_s || '0' }, :const_value)]},
                    label: "Send for Department Head approval",
                    additional_config: { type: 1 }
                  },
                  { wf_node: 40005,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, 'Customer Legal Documents Review Team') }]},
                    label: "Assign to Customer Legal Documents Review Team"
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Customer Legal Documents Review Team") }]},
                    label: "Assign to Customer Legal Documents Review Team"
                  },
                  { wf_node: 40007,
                    data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                    label: "Notify requester and Close ticket"
                  }
                ]
              }
            ]
          },
          { name: "Promote the self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                    label: "If ticket is raised through Email"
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
          }]
          ticket_workflow.push(reader_workflow)
          ticket_workflow.push(task_workflow)
          ticket_workflow
        end

        def facilities_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Security Camera Footage Access', 'Employee Swag'] ).pluck(:name, :id).to_h

          group_names = ["Workplace Services Team", "Workplace Maintenance Team", "Travel Desk Team", "Workplace Security Team", "#{common_ws_name_id} - Workplace Services Team", "#{common_ws_name_id} - Workplace Maintenance Team", "#{common_ws_name_id} - Travel Desk Team", "#{common_ws_name_id} - Workplace Security Team"]
          groups = current_workspace.groups.where(name: group_names).pluck(:name, :id).to_h
          ticket_workflow = [
            { name: "Prioritize VIP tickets", description: "Ticket from a VIP requester will be assigned a higher priority",
            status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "3", r: "1"}, 20002 => {c: "3", r: "2"}, 40001 => {c: "4", r: "1"}, 20004 => {c: "2", r: "1"}, 40002 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20004, 20004 => {1 => 40002}},
                label: "New ticket is created",
                nodes: [
                  { wf_node: 20004,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If user is a VIP"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                    label: "Set Priority as High"
                  }
                ]
              }
            ]
          },
          { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category",
            status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 20003 => {c: "2", r: "3"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {0 => 20003, 1 => 40002}, 20003 => {1 => 40003}},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Workplace Access and Security", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Workplace Access and Security"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Building and Grounds Maintenance", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Building and Grounds Maintenance"
                  },
                  { wf_node: 20003,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Travel", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Travel"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Workplace Security Team") }]},
                    label: "Assign to Workplace Security Team"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Workplace Maintenance Team") }]},
                    label: "Assign to Workplace Maintenance Team"
                  },
                  { wf_node: 40003,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Travel Desk Team") }]},
                    label: "Assign to Travel Desk Team"
                  }
                ]
              }
            ]
          },
          { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
            status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: catalog_items['Employee Swag'].to_s}]},
                flow: {1 => 40001, 40001 => 2},
                label: "Requested Item is 'Employee Swag'",
                nodes: [
                  { wf_node: 40001,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Travel Desk Team") }]},
                    label: "Assign to Travel Desk Team"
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
          { name: "Multiple Stage Approval", description: "Manages a multistage approval process for a requested item.",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 40004 => {c: "4", r: "2"}, 40006 => {c: "5", r: "2"}, 40007 => {c: "4", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: "Ticket is Raised",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Security Camera Footage Access'].to_s], subconditions: {}}]},
                    label: "Security Camera Footage Requested"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If VIP User"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Workplace Services Team") }]},
                    label: "Skip approvals and assign to Workplace Services Team"
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
                    label: "Send for Faciltiies Head Approval",
                    additional_config: { type: 1 }
                  }
                ]
              },
              { wf_node: 2,
                data: {performer: {"type" => "3"}, events: [{name: "approval_status", from: "--", to: "--"}]},
                flow: {2 => {2 => 40003, 1 => 40004}, 40004 => 3},
                label: "Approval",
                additional_config: { visible: 0, type: 1},
                nodes: [
                  { wf_node: 40003,
                    data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your Request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request \#{{ticket.id}} for&nbsp;{{ticket.service_request_item_names}} is rejected and will now be closed</p><p style=\"\"><br></p><p style=\"\">Please check the request details here&nbsp;{{ticket.portal_url}} for more details</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}<br></p>\n"}, {name: "status", value: "5"}]},
                    label: "Notify Requester and Close ticket"
                  },
                  { wf_node: 40004,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: current_account.users.find_by(email: 'andrea@freshservice.com')&.id.to_s || '0' }, :const_value)]},
                    label: "Send for Reporting Manager Approval",
                    additional_config: { type: 1 }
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Workplace Services Team") }]},
                    label: "Assign to Workplace Services Team"
                  },
                  { wf_node: 40007,
                    data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                    label: "Notify requester and Close ticket"
                  }
                ]
              }
            ]
          },
          { name: "Promote the self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                    label: "If ticket is raised through Email"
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
          }]

          ticket_workflow.push(reader_workflow)
          ticket_workflow.push(task_workflow)
          ticket_workflow
        end

        def all_purpose_workflows
          catalog_items = current_workspace.catalog_items.where(name: ['Windows Laptop Request', 'Book Travel Accomodation'] ).pluck(:name, :id).to_h
          group_names = ["Equipment Management Team", "Applications Management Team", "Request Management Team", "#{common_ws_name_id} - Equipment Management Team", "#{common_ws_name_id} - Applications Management Team", "#{common_ws_name_id} - Request Management Team"]
          groups = current_workspace.groups.where(name: group_names).pluck(:name, :id).to_h
          ticket_workflow = [
          { name: "Prioritize VIP tickets", description: "Tickets and service requests from a VIP requester will be assigned a higher priority",
            status: ::Workflow::STATES[:inactive], position: 1, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20004 => {c: "2", r: "1"}, 40002 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20004, 20004 => {1 => 40002}},
                label: "New ticket is created",
                nodes: [
                  { wf_node: 20004,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If user is a VIP"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "priority", value: "3"}]},
                    label: "Set Priority as High"
                  }
                ]
              }
            ]
          },
          { name: "Category-Based Ticket Routing", description: "New tickets will be assigned to respective groups based on the category",
            status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {1 => 40002}},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Office Equipment", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Office Equipment"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "ticket", name: "category", operator: "is", value: "Office Applications", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "--"}, {name: "item_category", value: "--"}], field_type: "default_category"}]},
                    label: "Category is Office Applications"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Equipment Management Team") }]},
                    label: "Assign to Equipment Management Team"
                  },
                  { wf_node: 40002,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Applications Management Team") }]},
                    label: "Assign to Applications Management Team"
                  }
                ]
              }
            ]
          },
          { name: "Notify Agent about Child Ticket addition", description: "When a child ticket is added to a parent ticket, the agent taking care of the parent ticket will be added as a watcher",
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
          { name: "Assign Ticket to First Responder", description: "When an agent replies to, or adds a note to an unassigned ticket, it gets assigned to him/her automatically",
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
          { name: "Reopen ticket when the requester responds", description: "When a requester replies to a ticket, it will be re-opened",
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
          { name: "Promote self service portal", description: "Closes all tickets coming in through email and email users to redirect them to the self service portal",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "4", r: "1"}, 40003 => {c: "5", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 40001}, 40001 => 40002, 40002 => 40003},
                label: "Ticket is created",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "source", operator: "is", value: "1"}]},
                    label: "If ticket is raised through Email"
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
          { name: "Approval for requested items", description: "An approval email will be sent to the reporting manager. Once approved, it will be sent to the fulfilment team. In case of rejection, the requester will be notified and the ticket will be closed",
            status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40002 => {c: "2", r: "2"}, 40001 => {c: "2", r: "1"}, 40003 => {c: "3", r: "1"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "requested_item_added", value: catalog_items['Book Travel Accomodation'].to_s}]},
                flow: {1 => 40001, 40001 => 2},
                label: "Requested Item is 'Book Travel Accomodation'",
                nodes: [
                  { wf_node: 40001,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)] },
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Request Management Team") }]},
                    label: "Assign to Request Management Team"
                  }
                ]
              }
            ]
          },
          { name: "Multistage Approval", description: "Manages a multistage approval process for a requested item",
            status: ::Workflow::STATES[:inactive], position: nil, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "3", r: "1"}, 40001 => {c: "4", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 20003 => {c: "4", r: "2"}, 40004 => {c: "5", r: "2"}, 40005 => {c: "4", r: "3"}, 40006 => {c: "6", r: "2"}, 40007 => {c: "5", r: "3"}},
            events: [
              { wf_node: 1,
                data: {performer: {"type" => "3"}, events: [{name: "ticket_action", value: "create"}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: "Ticket is raised",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", parent_value: "", value: [catalog_items['Windows Laptop Request'].to_s], subconditions: {}}]},
                    label: "Windows laptop requested"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: "requester", name: "job_title", operator: "contains", value: "CIO"}]},
                    label: "If VIP User"
                  },
                  { wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Equipment Management Team") }]},
                    label: "Skip approvals and assign to Equipment Management Team"
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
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
                    data: {any: [{evaluate_on: "ticket", name: "requested_catalog_items", operator: "includes_any", value: [catalog_items['Windows Laptop Request'].to_s], subconditions: {catalog_items['Windows Laptop Request'].to_s => [{name: "cost", operator: "greater_than", value: "1000", field_type: "cost"}]}}]},
                    label: "If laptop cost > $1000"
                  },
                  { wf_node: 40004,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '0' }, :const_value)]},
                    label: "Send for Department Head approval",
                    additional_config: { type: 1 }
                  },
                  { wf_node: 40005,
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Equipment Management Team") }]},
                    label: "Assign to Equipment Management Team"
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
                    data: {target: "ticket", actions: [{name: "group_id", value: common_groups_with_ws_name(groups, "Equipment Management Team") }]},
                    label: "Assign to Equipment Management Team"
                  },
                  { wf_node: 40007,
                    data: {target: "ticket", actions: [{name: "send_email_to_requester", email_subject: "Your request \#{{ticket.id}} is rejected", email_body: "<p style=\"\">Hi&nbsp;{{ticket.requester.name}}</p><p style=\"\"><br></p><p style=\"\">Your request for&nbsp;{{ticket.service_request_item_names}} is rejected.</p><p style=\"\"><br></p><p style=\"\">For more details please check :&nbsp;{{ticket.portal_url}}</p><p style=\"\"><br></p><p style=\"\">{{service_desk_name}}</p>\n"}, {name: "status", value: "5"}]},
                    label: "Notify requester and Close ticket"
                  }
                ]
              }
            ]
          }
          ]

          ticket_workflow.push(reader_workflow)
          ticket_workflow.push(task_workflow)
          ticket_workflow
        end

        def pcr_workflows
          pcr_workflows = [
            # PROBLEM WORKFLOWS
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
                      data: { target: 'change', proceed_when: 1, actions: [get_send_approval( { name: 'send_approval_mail', value: get_cab }, :change_old_cab), { name: 'status', value: '3' }]},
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
            },
            # RELEASE WORKFLOWS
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
                      data: {target: "release", actions: [{name: "send_email_to_group", email_to: current_workspace.groups.find_or_create_by(name: ["Release Team", "#{common_ws_name_id} - Release Team"]).try(:id).to_s, email_subject: "An emergency release request \#{{release.id}} created", email_body: "<p>Hi</p><p><br></p><p>An emergency release request \#{{release.id}} is raised by&nbsp;{{release.requester.name}}&nbsp;</p><p><br></p><p>Here are the details:</p><p>Subject:&nbsp;{{release.subject}}</p><p>Description:&nbsp;{{release.description}}</p><p><br></p><p>please find more details here:</p><p>{{release.url}}</p><p><br></p><p>{{service_desk_name}}<br></p>\n"}]},
                      label: "Send email to group"
                    }
                  ]
                }
              ]
            },
          ]
          pcr_workflows << {
              name: 'Send Approval mail to Owners of Impacted Services', description: "When a Change moves from 'Planning' to 'Awaiting Approval', send an approval mail to the owners of impacted Services", status: ::Workflow::STATES[:inactive], position: nil, module_id: 3, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
              events: [
                {
                  wf_node: 1,
                  data: { events: [{ name: 'status', from: Itil::ChangeConstants::PLANNING.to_s, to: Itil::ChangeConstants::APPROVAL.to_s }] },
                  flow: { 1 => 40001 },
                  label: 'Status is changed from Planning to Awaiting Approval ',
                  nodes: [
                    { wf_node: 40001,
                      data: { target: 'change', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: { 'user_data' => Va::Action::IMPACTED_SERVICES_OWNERS.to_s }, approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone] }, :change_user_data)] },
                      label: 'Send approval mail to Owners of impacted services'
                    }
                  ]
                }
              ]
            } unless current_account.itam_powered_from_device42?
          pcr_workflows
        end

        def task_workflow
          {
            name: "Reopen Tickets if Tasks are reopened", description: 'When a task is reopened, automatically parent ticket will be reopened.',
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
          }
        end

        def asset_workflow
          hardware_id = current_account.ci_types.hardware.id
          [
            # ASSET WORKFLOWS
            {
              name: "Notify User about Asset Assignment", description: 'When an asset is assigned to a user, he/she gets automatically notified.',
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
              name: "Asset Recovery Process", description: 'When an asset is returned by a user, automatically set status to In Stock.',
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
            }
          ]
        end

        def reader_workflow
          { name: "Service Item Approval/Routing with Custom Objects",
            description: 'Sample workflow that uses the information inside the Service Item Approvals Custom object to route the ticket to appropriate approvers and agent groups.',
            position: 7, module_id: 1,
            additional_config: { 1 => {c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'}},
            status: ::Workflow::STATES[:inactive], additional_configs: { 1 => { c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'} },
            events: [
                {
                    wf_node: 1,
                    data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}] },
                    flow: {1 => 60001, 60001 => 20001, 20001 => {1 => 40001}}, additional_config: nil,
                    label: 'Ticket is raised',
                    nodes: [
                        {
                            label: 'Read from service item approvals',
                            wf_node: 60001,
                            data: { all: [ { name: 'item_name', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' } ],
                            evaluate_on: get_business_object_id, order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'}
                        },
                        {
                            label: 'Record returned? ',
                            wf_node:20001,
                            data:{ any: [{ evaluate_on:'60001', name:'approver', parent_type:'reader', parent_value:'60001',
                                           multilevel_key:'R1 - Read from service item approvals', operator:'is_not_empty'}]}
                        },
                        {
                            label:'Send approval mail to r1 - read from service item approvals.approver ',
                            wf_node:40001,
                            data:{ target:'ticket', proceed_when: 1, actions:[
                                get_send_approval({ name: 'send_approval_mail', value: 'approver',
                                  readers:[{ 'id': 'R1', 'node_id': 60001, 'value': 'approver', 'name': 'R1.Approver', 'parent': 'reader' }] }, :readers),
                                {
                                  name: 'set_nested_fields', value: 'category', multilevel_key: 'R1 - Read from service item approvals', rule_type: 'nested_rule',
                                  nested_rules: [ { name: 'sub_category', value: ''}, { name: 'item_category', value: '' }],
                                  field_type: 'default_category', category_name: 'category', parent_value: 60001, parent_type: 'reader'
                                },
                                { name:'group_id', value:'agent_group', parent_type:'reader', parent_value:'60001', multilevel_key:'R1'},
                            ]}
                        }
                    ]
                }
            ]
          }
        end

        def asset_scheduled_workflows_with_orch
          return unless current_account.workflow_orchestration?
          [
            # Asset Scheduled Workflows with Orchestration Node
            {
              name: "Start VMs based on Business Hours",
              description: "This sample automator combines the use of orchestration to start AWS VMs based on Business Hours. Clone this workflow and customize to it suit your specific flows.",
              status: ::Workflow::STATES[:inactive], module_id: ::Workflow::WF_MODULES_LIST['configitem'], workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
              additional_config: {:asset_type_id => aws_vm_id, 1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 70001 => {c: "3", r: "1"}, 20003 => {c: "4", r: "1"}, 40002 => {c: "4", r: "2"}},
              events: [
                {
                  label: "Run daily at 09:00 AM",
                  wf_node: 1,
                  data: {schedule_data: {"timezone" => "London", "type" => 10001, "hour" => 9, "minute" => 0}},
                  flow: {1 => 20001, 20001 => {1 => 70001}, 70001 => 2},
                  nodes: [
                    {
                      label: "Development VMs?",
                      wf_node: 20001,
                      data: {all: [{evaluate_on: "asset", name: "description", parent_value: "", multilevel_key: "Asset Fields",
                                     multilevel_label: "Asset Fields.Description", operator: "contains", value: "Development"}]}
                    },
                    {
                      label: "Start instance",
                      wf_node: 70001,
                      additional_config: {type: 2},
                      data: {name: "trigger_app", value: "startInstance", orch_configs: "AWS",
                             params: {"region" => "{{asset.region}}", "instance_id" => "{{asset.instance_id}}"}, app_name: "aws_ec2_-_orch", label_id: "1", osr_config: {}}
                    }
                  ]
                },
                {
                  label: "Orchestration Listener",
                  wf_node: 2,
                  data: {performer: {"type" => "3"}, events: []},
                  flow: {2 => 20003, 20003 => {0 => 40002}},
                  additional_config: {visible: 0, type: 2},
                  nodes: [
                    {
                      label: "2xx response?",
                      wf_node: 20003,
                      data: {any: [{evaluate_on: "70001", name: "meta.status_code", parent_type: "orchestration", parent_value: "70001",
                                     multilevel_key: "A1 - Start instance", multilevel_label: "A1.meta.status_code", operator: "greater_than_or_eql", value: "200"}]}
                    },
                    {
                      label: "Send email to managed by group",
                      wf_node: 40002,
                      data: {target: "asset", actions: [{name: "send_email_to_group", email_to: "0", email_subject: "Failed to boot up instance {{asset.instance_id}}",
                                                           email_body: "<p>Failed to boot up instance {{asset.instance_id}}</p><p>Error:&nbsp;{{A1.meta.system_message}}</p>\n"}]}
                    }
                  ]
                }
              ]
            },
            {
              name: "Stop VMs based on Business Hours",
              description: "This sample automator combines the use of orchestration to stop AWS VMs based on Business Hours. Clone this workflow and customize to it suit your specific flows.",
              status: ::Workflow::STATES[:inactive], module_id: ::Workflow::WF_MODULES_LIST['configitem'], workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
              additional_config: {:asset_type_id => aws_vm_id, 1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 70001 => {c: "3", r: "1"}, 20003 => {c: "4", r: "1"}, 40002 => {c: "4", r: "2"}},
              events: [
                {
                  label: "Run daily at 09:00 AM",
                  wf_node: 1,
                  data: {schedule_data: {"timezone" => "London", "type" => 10001, "hour" => 19, "minute" => 0}},
                  flow: {1 => 20001, 20001 => {1 => 70001}, 70001 => 2},
                  nodes: [
                    {
                      label: "Development VMs?",
                      wf_node: 20001,
                      data: {all: [{evaluate_on: "asset", name: "description", parent_value: "", multilevel_key: "Asset Fields",
                                     multilevel_label: "Asset Fields.Description", operator: "contains", value: "Development"}]}
                    },
                    {
                      label: "Stop instance",
                      wf_node: 70001,
                      additional_config: {type: 2},
                      data: {name: "trigger_app", value: "stopInstance", orch_configs: "AWS",
                             params: {"region" => "{{asset.region}}", "instance_id" => "{{asset.instance_id}}"}, app_name: "aws_ec2_-_orch", label_id: "1", osr_config: {}}
                    }
                  ]
                },
                {
                  label: "Orchestration Listener",
                  wf_node: 2,
                  data: {performer: {"type" => "3"}, events: []},
                  flow: {2 => 20003, 20003 => {0 => 40002}},
                  additional_config: {visible: 0, type: 2},
                  nodes: [
                    {
                      label: "2xx response?",
                      wf_node: 20003,
                      data: {any: [{evaluate_on: "70001", name: "meta.status_code", parent_type: "orchestration", parent_value: "70001",
                                     multilevel_key: "A1 - Stop instance", multilevel_label: "A1.meta.status_code", operator: "greater_than_or_eql", value: "200"}]}
                    },
                    {
                      label: "Send email to managed by group",
                      wf_node: 40002,
                      data: {target: "asset", actions: [{name: "send_email_to_group", email_to: "0", email_subject: "Failed to boot up instance {{asset.instance_id}}",
                                                           email_body: "<p>Failed to boot up instance {{asset.instance_id}}</p><p>Error:&nbsp;{{A1.meta.system_message}}</p>\n"}]}
                    }
                  ]
                }
              ]
            }
          ]
        end

        def ticket_scheduled_workflow_onboarding
          # onboarding_item = @account.catalog_items.active.find_by(display_id: 5)
          # return unless onboarding_item.present?
          [{
            name: "Automate Tasks 2 days before an Employee's Join Date", description: "This sample automator runs a set of actions based on the join date entered on an employee onboarding request. Clone this workflow and customize it to automate your specific onboarding process.",
            status: scheduled_wf_status, module_id: ::Workflow::WF_MODULES_LIST['ticket'],
            workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
            additional_config: { 1 => { c:"1", r:"1" }, 20001 => { c:"2", r:"1" }, 65001 => { c:"3", r:"1" }, 20002 => { c:"3", r:"2"}, 40001 => { c:"4", r:"2" } },
            events: [
              {
                label: "Run daily at 10:00 AM",
                wf_node: 1,
                data: { schedule_data: { "timezone" => "London", "type" => 10001, "hour" => 10, "minute" => 0 } },
                flow: { 1 => 20001, 20001 => { 1 => 65001 }, 65001 => 20002, 20002 => { 1 => 40001 } },
                nodes: [
                  {
                    label: "Ticket fields.source is employee onboarding",
                    wf_node: 20001,
                    data: {all: [{evaluate_on: "ticket", name: "source", parent_value: "", multilevel_key: "Ticket Fields",
                                   multilevel_label: "Ticket Fields.Source", operator: "is", value: "13"}]}
                  },
                  {
                    label: "Get Employee's Date of Join",
                    wf_node: 65001,
                    data: {output_type: "5", exp_body: "'{{ticket.onboarding_request.actor_1.cf_date_of_joining_iso}}'",
                           title: "Get Employee's Date of Join", label_id: "1"}
                  },
                  {
                    label: "E1.result is exactly days 2 away",
                    wf_node: 20002,
                    data: {all: [{evaluate_on: "65001", name: "result", parent_type: "expression", parent_value: "65001",
                                   multilevel_key: "E1 - Extract Emp Join Date from Placeholders", multilevel_label: "E1.Result",
                                   operator: "exactly_away", value: "2"}]}
                  },
                  {
                    label: "Create Tasks and Add Reminders",
                    wf_node: 40001,
                    data: {
                      target: "ticket", actions: [
                        {
                          name: "add_task", title: "Set up Workstation",
                          note: "<ul><li>Ensure a workstation is assigned for {{ticket.onboarding_request.actor_1.cf_employee_name}}\n\n</li><li>Facilities will help clear up any content left by a previous occupant</li></ul>",
                          group_belongs: "", assign_to: "0", notify_before: "0", due_in: "86400", add_task0: "Set up Workstation", identity: "add_task0"
                        },
                        {
                          name: "add_task", title: "Set up Laptop", note: "<ul><li>Assign Laptop from the inventory based on the manager's requirement</li><li>Deploy necessary software and applications</li><li>Create user in Identity management system and add the user to the relevant groups </li></ul>",
                          group_belongs: "", assign_to: "0", notify_before: "0", due_in: "86400", add_task1: "Set up Laptop", identity: "add_task1"
                        },
                        {
                          name: "add_note", body_html_add_note2: "<p>{{ticket.onboarding_request.actor_1.cf_employee_name}} is joining in 2 days, please ensure all onboarding-related tasks are done to ensure productivity for the new joiner on their first day. </p>\n",
                          identity: "add_note2"
                        }
                      ]
                    }
                  }
                ]
              }
            ]
          }]
        end

        def ticket_scheduled_workflow_offboarding
          offboarding_item = current_workspace.catalog_items.active.where('name = ? OR icon_name = ?', 'Employee Off-boarding', 'employee-offboarding-new').first
          return unless offboarding_item.present?
          [{
            name: "Automate Offboarding Tasks on Employee's Date of Leaving",
            description: "This sample automator runs a set of actions based on the date of leaving entered on an employee offboarding request. Clone this workflow and customize it to automate your specific onboarding process.",
            status: ::Workflow::STATES[:inactive], module_id: ::Workflow::WF_MODULES_LIST['ticket'], workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
            additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
            events: [
              {
                label: "Run daily at 10:00 AM",
                wf_node: 1,
                data: {schedule_data: {"timezone" => "London", "type" => 10001, "hour" => 18, "minute" => 30}},
                flow: {1 => 20001, 20001 => {1 => 40001}},
                nodes: [
                  {
                    label: "Date of Leaving is Current Date?",
                    wf_node: 20001,
                    data: {all: [{evaluate_on: "ticket", name: "requested_catalog_items", parent_value: "", multilevel_key: "Ticket Fields",
                                   multilevel_label: "Ticket Fields.Requested items", operator: "includes_any", value: ["#{offboarding_item.id}"],
                                   subconditions: {"#{offboarding_item.id}" => [{name: "cf_end_date_#{current_account.id}", operator: "is", value: "current_date",
                                                                                rhs_field_type: "date", rhs_parent_value: "system", rhs_multilevel_key: "System",
                                                                                rhs_multilevel_label: "System.Current Date", field_type: "custom_date"}]}}]}
                  },
                  {
                    label: "Add off-boarding tasks and notes",
                    wf_node: 40001,
                    data: {target: "ticket", actions: [{name: "add_task", title: "Offboarding Tasks", note: "<ul><li>Move user to leavers org unit</li><li>Revoke app access</li><li>Transfer file ownership to reporting manager</li><li>Wipe Mobile Device and Laptop</li></ul>",
                                                          group_belongs: "", assign_to: "0", notify_before: "0", due_in: "1800", add_task0: "Offboarding Tasks", identity: "add_task0"},
                                                         {name: "add_note", body_html_add_note1: "<p>Please ensure that all offboarding activities for {{ticket.ri_16_cf_employee_name}} are completed by tomorrow (EoD)</p>\n", identity: "add_note1"}]}
                  }
                ]
              }
            ]
          }]
        end

        def asset_scheduled_workflows
          wfs = [
            # Asset Scheduled Workflows
            {
              name: "Reminder Notifications 10 days before Warranty Expiry",
              description: "This sample automator sends out a reminder notification 10 days before the warranty expiry date of a hardware asset. Clone this workflow and customize it to automate your specific flows.",
              status: scheduled_wf_status, module_id: ::Workflow::WF_MODULES_LIST['configitem'], workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
              additional_config: {:asset_type_id => hardware_id, 1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                {
                  label: "Run daily at 10:00 AM",
                  wf_node: 1,
                  data: {schedule_data: {"timezone" => "London", "type" => 10001, "hour" => 10, "minute" => 0}},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  nodes: [
                    {
                      label: "Warranty expiry date is exactly 10 days away?",
                      wf_node: 20001,
                      data: {all: [{evaluate_on: "asset", name: "warranty_expiry_date_#{hardware_id}", parent_value: "",
                                     multilevel_key: "Asset Fields", multilevel_label: "Asset Fields.Warranty Expiry Date",
                                     operator: "exactly_away", value: "10", field_type: "custom_date", getter: "custom_field"}]}
                    },
                    {
                      label: "Send email to managed by group",
                      wf_node: 40001,
                      data: {target: "asset", actions: [{name: "send_email_to_group", email_to: "0", email_subject: "Warranty for {{asset.name}} is approaching expiry in 10 days",
                                                           email_body: "<p>Warranty for {{asset.name}} is approaching expiry in 10 days, please take the necessary steps to renew the warranty if applicable.</p>\n"}]}
                    }
                  ]
                }
              ]
            },
            {
              name: "Update Asset State if the Last Audit Date was more than 30 days ago",
              description: "This sample automator is used to update the state of an asset if it hasn't been audited in the last 30 days. Clone this workflow and customize it to automate your specific flows.",
              status: scheduled_wf_status, module_id: ::Workflow::WF_MODULES_LIST['configitem'], workflow_type:  ::Workflow::SCHEDULE_TYPES[:daily],
              additional_config: {:asset_type_id => hardware_id, 1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                {
                  label: "Run daily at 10:00 AM",
                  wf_node: 1,
                  data: {schedule_data: {"timezone" => "London", "type" => 10001, "hour" => 10, "minute" => 0}},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  additional_config: nil,
                  nodes: [
                    {
                      label: "Last audit date is at least 30 days ago",
                      wf_node: 20001,
                      data: {all: [{evaluate_on: "asset", name: "last_audit_date_#{hardware_id}", parent_value: "",
                                     multilevel_key: "Asset Fields", multilevel_label: "Asset Fields.Last Audit Date",
                                     operator: "atleast_ago", value: "30", field_type: "custom_date", getter: "custom_field"}]}
                    },
                    {
                      label: "Set asset state as missing",
                      wf_node: 40001,
                      data: {target: "asset", actions: [{name: "asset_state_#{hardware_id}", value: "2", field_type: "custom_dropdown", setter: "custom_field"}]}
                    }
                  ]
                }
              ]
            }
          ]
          wfs.push(*asset_scheduled_workflows_with_orch)
          wfs
        end

        def blank_template_workflows
          []
        end

        def template_type
          Current.workspace_creation_seeding[:template_type]
        end

        def workspace_id
          Current.workspace_creation_seeding[:workspace_id]
        end

        def workspace_name
          current_workspace.name
        end

        def common_ws_name_id
          "#{workspace_name} #{workspace_id}"
        end

        def common_groups_with_ws_name(group_name, team_name)
          group_name[team_name] || group_name["#{common_ws_name_id} - #{team_name}"]
        end

        def get_send_approval(data, meta_info)
          # note - Handling only done for current formats. Any further additional to send_approval_mail should be configured in new format
          return data unless current_account.er_wf_approval_group_ui_migration?

          if current_account.parallel_approvals?
            data[:group_name] = 'Group 1'
            data[:default_template] = 0
            data[:approval_type] = 1 if data[:approval_type].nil?
          end

          case meta_info
          when :const_value
            get_const_value(data)
          when :readers
            get_readers(data)
          when :change_old_cab
            get_change_old_cab(data)
          when :change_user_data
            get_change_user_data(data)
          end
        end

        def get_const_value(data)
          data[:value] = ((data[:value].to_i > 0) ? [{ type: 'user_data', value: data[:value].to_i }] : [{ type: 'const_users', value: data[:value].to_i }])
          data[:meta] = {}
          data
        end

        def get_readers(data)
          data[:value] = [{ type: 'readers', value: 'R1.approver' }]
          data[:meta] = {}
          data[:meta][:readers] = { R1: { approver: data.delete(:readers).first } }
          data
        end

        def get_change_old_cab(data)
          value = []
          cab_data = []
          data[:value].each do |key, val|
            value << { type: 'cab_agents', value: val.first.to_i }
            cab_data << key.to_i
          end
          data[:value] = value
          data[:meta] = {}
          data[:meta][:cab_data] = cab_data
          data
        end

        def get_change_user_data(data)
          value = []
          data[:value].each do |_key, val|
            value << ((val.to_i > 0) ? { type: 'user_data', value: val.to_i } : { type: 'const_users', value: val.to_i })
          end
          data[:value] = value
          data[:meta] = {}
          data
        end

        def get_cab
          cab = current_account.cabs.find_by(name: "Change Planning")
          cab_agent = cab.agents.first if cab.present?
          { cab.try(:id).to_s => [cab_agent.try(:id).to_s] }
        end

        def get_business_object_id
          current_workspace.ws_business_objects.find_by(title: 'Service Item Approvals')&.id
        end

        def aws_vm_id
          ref_id = (current_account.advanced_cloud_hierarchy_migration? && !current_account.itam_cloud_compute_old?) ? Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm] : Cmdb::CmdbConstants::CI_TYPES[:aws_vm]
          current_account.ci_types.find_by(ref_id: ref_id).id
        end

        def hardware_id
          current_account.ci_types.hardware.id
        end

        def scheduled_wf_status
          ::Workflow::STATES[:inactive]
        end
      end
    end
  end
end
