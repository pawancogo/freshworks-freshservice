# frozen_string_literal: true

module Seeds
  module Account
    module Msp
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
              next if current_account.workflows.find_by(name: workflow[:name])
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
          [
            { name: "Notify Agent about Child Ticket Updates", description: "When a child ticket is added to a parent ticket, the agent taking care of the parent ticket will be added as a watcher",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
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
              status: ::Workflow::STATES[:inactive], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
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
            { name: "Reopen tickets when the contact responds", description: "When a contact replies to a ticket, it will be re-opened",
              status: ::Workflow::STATES[:inactive], position: 4, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "2"}, events: [{name: "reply_sent"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "When contact replies",
                  nodes: [
                    { wf_node: 20001,
                      data: {all: [
                          {evaluate_on: "ticket", name: "status", operator: "includes", value: [::Ticket::TicketField::TicketStatus::RESOLVED.to_s, ::Ticket::TicketField::TicketStatus::CLOSED.to_s]}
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
            # TASK WORKFLOWS
            {
              name: 'Reopen Tickets if Tasks are reopened', description: 'When a task is reopened, automatically parent Ticket will be reopened.',
              status: ::Workflow::STATES[:inactive], position: 1, module_id: ::Workflow::WF_MODULES_LIST['ittask'], additional_config: {task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c:'3', r:'1'}},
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
          ].tap do |workflows|
            # SERVICE CATALOG WORKFLOWS
            return workflows unless current_account.features_included?(:service_catalog)
            workflows.push(category_based_ticket_routing)
            workflows.push(approval_for_requested_items)
          end
        end

        def category_based_ticket_routing
          group_names = current_account.groups.where(name: ["Helpdesk Monitoring Team", "Network Team", "Application Support Team", "Infrastructure Team"]).pluck(:name, :id).to_h
          {
            name: 'Category-Based Ticket Routing', description: 'Automatically routes support tickets to the appropriate team or agent based on predefined categories',
            status: ::Workflow::STATES[:inactive], position: 5, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 20002 => {c: "2", r: "2"}, 20003 => {c: "2", r: "3"}, 20004 => {c: "2", r: "4"}, 40001 => {c: "3", r: "1"}, 40002 => {c: "3", r: "2"}, 40003 => {c: "3", r: "3"}, 40004 => {c: "3", r: "4"}},
            events: [
              { wf_node: 1,
                data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}, {name: 'ticket_action', value: 'update'}]},
                flow: {1 => 20001, 20001 => {0 => 20002, 1 => 40001}, 20002 => {0 => 20003, 1 => 40002}, 20003 => {0 => 20004, 1 => 40003}, 20004 => {1 => 40004}},
                label: "Ticket is created or updated",
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: 'ticket', name: 'category', operator: 'is', value: 'Hardware', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: '--'}, {name: 'item_category', value: '--'}], field_type: 'default_category'}]},
                    label: "Category is Hardware"
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: 'ticket', name: 'category', operator: 'is', value: 'Software', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: '--'}, {name: 'item_category', value: '--'}], field_type: 'default_category'}]},
                    label: "Category is Software"
                  },
                  { wf_node: 20003,
                    data: {any: [{evaluate_on: 'ticket', name: 'category', operator: 'is', field_type: 'default_category', value: 'Network', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: '--'}, {name: 'item_category', value: '--'}]}]},
                    label: "Category is Network"
                  },
                  { wf_node: 20004,
                    data: {any: [{evaluate_on: 'ticket', name: 'category', operator: 'is', value: 'Other', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: ''}, {name: 'item_category', value: ''}], field_type: 'default_category'}]},
                    label: "Any other category"
                  },
                  { wf_node: 40001,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Infrastructure Team'] }]},
                    label: "Assign to Infrastructure Team"
                  },
                  { wf_node: 40002,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Application Support Team'] }]},
                    label: "Assign to Application Support Team"
                  },
                  { wf_node: 40003,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Network Team'] }]},
                    label: "Assign to Network Team"
                  },
                  { wf_node: 40004,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Helpdesk Monitoring Team'] }]},
                    label: "Assign to Helpdesk Monitoring Team"
                  }
                ]
              }
            ]
          }
        end

        def approval_for_requested_items
          catalog_items = current_account.catalog_items.where(name: ['Windows Laptop'] ).pluck(:name, :id).to_h
          group_names = current_account.groups.where(name: ['Service Delivery Team']).pluck(:name, :id).to_h
          {
            name: 'Approval for requested items', description: "If the request is from a VIP, it is directly assigned without approvals. Otherwise it goes to their reporting manager for approval. If approved, it proceeds; if rejected, the contact is notified and the ticket is closed.",
            status: ::Workflow::STATES[:inactive], position: 6, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 20002 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'}, 40002 => {c: '3', r: '2'}, 40003 => {c: '3', r: '3'}, 40004 => {c: '4', r: '2'}},
            events: [
              { wf_node: 1,
                data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001, 0 => 40002}, 40002 => 2},
                label: 'Ticket is raised',
                nodes: [
                  { wf_node: 20001,
                    data: {any: [{evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', parent_value: '', value: [catalog_items['Windows Laptop'].to_s], subconditions: {}}]},
                    label: 'Windows laptop requested'
                  },
                  { wf_node: 20002,
                    data: {any: [{evaluate_on: 'requester', name: 'vip_user', parent_value: '', multilevel_key: 'Contact Fields', multilevel_label: 'Contact Fields.VIP Contact', operator: 'selected'}]},
                    label: 'If VIP User'
                  },
                  { wf_node: 40001,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Service Delivery Team'] }]},
                    label: 'Skip approvals and assign to Service Delivery Team'
                  },
                  { wf_node: 40002,
                    data: { target: 'ticket', proceed_when: 1, actions: [get_send_approval({ name: 'send_approval_mail', value: '-3' }, :const_value)]},
                    label: 'Send for Reporting Manager approval',
                    additional_config: { type: 1 }
                  }
                ]
              },
              { wf_node: 2,
                data: {performer: {'type' => '3'}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                flow: {2 => {1 => 40004, 2 => 40003}},
                label: 'Approval',
                additional_config: { visible: 0, type: 1},
                nodes: [
                  { wf_node: 40003,
                    data: {target: 'ticket', actions: [{name: 'status', value: '5'}]},
                    label: 'Set status as closed'
                  },
                  { wf_node: 40004,
                    data: {target: 'ticket', actions: [{name: 'group_id', value: group_names['Service Delivery Team'] }]},
                    label: 'Assign to Service Delivery Team'
                  }
                ]
              }
            ]
          }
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
            s.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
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
            s.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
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

        def get_send_approval(data, meta_info)
          return data unless current_account.er_wf_approval_group_ui_migration?

          data.tap do |d|
            d[:group_name] = 'Group 1'
            d[:default_template] = 0
            d[:approval_type] = 1
          end

          get_const_value(data)
        end

        def get_const_value(data)
          data[:value] = [{ type: 'const_users', value: data[:value].to_i }]
          data[:meta] = {}
          data
        end
      end
    end
  end
end
