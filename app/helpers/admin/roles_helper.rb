module Admin::RolesHelper
  include RolesCommonHelper

  # *************************** Tickets **************************
  TICKETS_SECTION = [
    { dom_type: 'check_box', id: 'reply_ticket' },
    { dom_type: 'check_box', id: 'forward_ticket' },
    { dom_type: 'check_box', id: 'edit_note_choice', privilege: '0', class: 'nested',
      children: [{ dom_type: 'radio_button', id: 'edit_note' }, { dom_type: 'radio_button', id: 'edit_note_own', class: 'default_on_select' }] },
    { dom_type: 'check_box', id: 'edit_conversation' },
    { dom_type: 'check_box', id: 'merge_or_split_ticket' },
    { dom_type: 'check_box', id: 'edit_ticket_properties' },
    { dom_type: 'check_box', id: 'manage_ticket_tasks', class: 'nested',
      children: [
        {
          dom_type: 'check_box', id: 'reorder_ticket_tasks'
        },
        {
          dom_type: 'check_box', id: 'edit_ticket_tasks_dependency'
        }
      ]
    },
    { dom_type: 'check_box', id: 'view_time_entries', class: 'nested',
      children: [{ dom_type: 'radio_button', id: 'edit_time_entries' },
                 { dom_type: 'radio_button', id: 'edit_time_entries_false',
                   privilege: '0', class: 'default_on_select' }] },
    { dom_type: 'check_box', id: 'csat_response_view' },
    { dom_type: 'check_box', id: 'delete_ticket' },
    { dom_type: 'check_box', id: 'manage_status_page_incidents', feature: 'status_page', class: 'nested',
      children: [{ dom_type: 'hidden_field', id: 'delete_status_page_incidents', feature: 'status_page' }] }
  ]

  # *************************** Major Incident **************************
  MI_TICKET_SECTION = [{ dom_type: 'check_box', id: 'mi_create', class: 'nested',
                        children: [
                          { dom_type: "hidden_field", id: "mi_promote" },
                          { dom_type: 'check_box', id: 'mi_demote' }
                        ]
  },
                       { dom_type: 'check_box', id: 'create_post_incident_report', class: 'nested',
                            children: [{
                              dom_type: 'hidden_field', id: 'manage_post_incident_report'
                            }]
  }
                       ]

  # *************************** Doc gen privileges **************************
  DOC_GEN_TICKET_SECTION = [{ dom_type: 'check_box', id: 'generate_view_docs', class: 'nested',
                         children: [
                           { dom_type: 'check_box', id: 'generate_view_restricted_docs' }
                         ]
                       }]

  NEW_DOC_GEN_TICKET_SECTION = [{ dom_type: 'check_box', id: 'view_requested_document', class: 'nested',
                         children: [
                           { dom_type: 'check_box', id: 'delete_requested_document' },
                           { dom_type: 'check_box', id: 'generate_requested_document' },
                           { dom_type: 'check_box', id: 'view_requested_document_restricted' },
                           { dom_type: 'check_box', id: 'delete_requested_document_restricted' },
                           { dom_type: 'check_box', id: 'generate_requested_document_restricted' }
                         ]
                       }]

  # *************************** ITOM ZOOM Phase 1 ERM flag check **************************
  ITOM_ZOOM_TICKET_SECTION = [{ dom_type: 'check_box', id: 'delete_meeting'
                            }]

  def ticket_section
    tickets_children = TICKETS_SECTION.deep_dup.tap do |children|
      children << { dom_type: 'check_box', id: 'notify_oncall_responders' } if current_account.oncall_scheduling_enabled?
      children.concat(MI_TICKET_SECTION) if current_account.features_included?(:major_incident)
      children.concat(ITOM_ZOOM_TICKET_SECTION)
      current_account.esm_doc_list_view_m1? ? children.concat(NEW_DOC_GEN_TICKET_SECTION) : children.concat(DOC_GEN_TICKET_SECTION)
    end
    {
      dom_type: 'label', id: 'tickets',
      children: [
        { dom_type: 'check_box', id: 'manage_tickets', class: 'nested', children: tickets_children }
      ]
    }
  end

  # *************************** Problems **************************
  PROBLEM_SECTION = [
    {
      dom_type: 'check_box', id: 'create_problems', info_message: true
    },
    {
      dom_type: 'check_box', id: 'edit_problems'
    },
    {
      dom_type: 'check_box', id: 'delete_problems'
    },
    {
      dom_type: 'check_box', id: 'manage_problem_tasks', class: 'nested',
      children: [
        {
          dom_type: 'check_box', id: 'reorder_problem_tasks'
        },
        {
          dom_type: 'check_box', id: 'edit_problem_tasks_dependency'
        }
      ]
    }
  ]

  def problem_section
    {
      dom_type: 'label', id: 'problems', feature: 'itil_modules',
      children: [
        { dom_type: 'check_box', id: 'view_problems', class: 'nested', children: PROBLEM_SECTION }
      ]
    }
  end

  # *************************** Changes **************************
  CHANGE_SECTION = [
    {
      dom_type: 'check_box', id: 'create_changes', info_message: true
    },
    {
      dom_type: 'check_box', id: 'edit_changes'
    },
    {
      dom_type: 'check_box', id: 'delete_changes'
    },
    {
      dom_type: 'check_box', id: 'manage_change_tasks', class: 'nested',
      children: [
        {
          dom_type: 'check_box', id: 'reorder_change_tasks'
        },
        {
          dom_type: 'check_box', id: 'edit_change_tasks_dependency'
        }
      ]
    }
  ]

  def change_section
    {
      dom_type: 'label', id: 'changes', feature: 'itil_modules',
      children: [
        { dom_type: 'check_box', id: 'view_changes', class: 'nested', children: CHANGE_SECTION }
      ]
    }
  end

  # *************************** Releases **************************
  RELEASE_SECTION = [
    {
      dom_type: 'check_box', id: 'create_releases', info_message: true
    },
    {
      dom_type: 'check_box', id: 'edit_releases'
    },
    {
      dom_type: 'check_box', id: 'delete_releases'
    },
    {
      dom_type: 'check_box', id: 'manage_release_tasks', class: 'nested',
      children: [
        {
          dom_type: 'check_box', id: 'reorder_release_tasks'
        },
        {
          dom_type: 'check_box', id: 'edit_release_tasks_dependency'
        }
      ]
    }
  ]

  def release_section
    {
      dom_type: 'label', id: 'releases', feature: 'itil_modules',
      children: [
        { dom_type: 'check_box', id: 'view_releases', class: 'nested', children: RELEASE_SECTION }
      ]
    }
  end

   # *************************** Alerts ******************************

  ALERT_SECTION = { dom_type: "label", id: "alerts", feature: "alert_management", # used in place of alert_management_enabled?
    children:       [{ dom_type: "check_box", id: "view_alerts", class: "nested",
         children:            [{ dom_type: "check_box", id: "manage_alerts"}]
       }]
  }

   # *************************** On-call schedules ******************************

  ONCALL_SECTION = {
    dom_type: "label",
    id: "oncall_schedule",
    feature: "oncall_scheduling",
    children: [
      {
        dom_type: "check_box",
        id: "view_schedules",
        class: "nested",
        children: [
          {
            dom_type: "check_box",
            id: "override_shifts",
            class: "nested",
            children: [
              {
                dom_type: "check_box",
                id: "manage_schedules"
              }
            ]
          }
        ]
      },
      {
        dom_type: "check_box",
        id: "delegate_oncall_shifts"
      }
    ]
  }

  # *************************** CMDB ******************************
  CMDB_SECTION = {dom_type: "label", id: "cmdb", feature: "cmdb",
                  children:                     [{dom_type: "check_box", id: "view_ci", class: "nested",
                      children:                         [{dom_type: "check_box", id: "manage_ci", class: "manage", info_message: true},
                         {dom_type: "check_box", id: "delete_ci", class: "enable_manage"}]

                     },
                     {dom_type: "check_box", id: "manage_cost", info_message: true}
                    ]
  }

    CONTRACT_SECTION = { dom_type: "label", id: "contracts", feature: "cmdb",
      children:         [{ dom_type: "check_box", id: "view_contracts", class: "nested", feature: "contract",
           children:              [{ dom_type: "check_box", id: "manage_contracts", class: "manage"},
              { dom_type: "check_box", id: "delete_contracts", class: "enable_manage"}]

         }]
    }

  # *************************** Projects ******************************

  PROJECT_SECTION = { dom_type: "label", id: "projects", feature: "project",
                      children: [{ dom_type: "check_box", id: "view_projects", class: "nested",
                                   children: [
                                       { dom_type: "radio_button",    id: "manage_own_projects", class: "nested manage",
                                         children:                [ { dom_type: "check_box", id: "delete_own_projects" } ] },
                                       { dom_type: "radio_button",    id: "manage_all_projects", class: "nested manage",
                                         children:                [ { dom_type: "check_box", id: "delete_all_projects" } ] }
                                   ]
                                 }]
  }

  # *************************** V3 Projects ******************************

  FR_PM_SECTION = { dom_type: "label", id: "frprojects", feature: "fr_project",
    children:       [
       {
           dom_type: "check_box", privilege: "view_projects", id: "fr_view_projects", show_tooltip: true, class: "nested",
           children: [
               { dom_type: "check_box", privilege: "work_on_projects", id: "fr_work_on_projects", show_tooltip: true, class: "nested",
                 children: [
                     { dom_type: "check_box", privilege: "manage_own_projects", id: "fr_manage_own_projects", show_tooltip: true}
                 ]
               }
           ]
        }
    ]
  }

  # *************************** announcements **********************

  ANNOUNCEMENT_SECTION = { dom_type: "label", id: "announcements",
    children:       [{ dom_type: "check_box", id: "create_announcements", class: "nested",
         children:            [{ dom_type: "radio_button", id: "edit_announcements" },
            { dom_type: "radio_button", id: "edit_announcements_false",
              privilege: "0", class: "default" }]
       },
       { dom_type: "check_box", id: "delete_announcements"}]
  }

  # *************************** Solutions **************************

  def solution_section
    solution_permissions = { dom_type: "label", id: "solutions",
                            children: [{ dom_type: "check_box", id: "view_solutions", class: "nested", info_message: true,
                                        children:  [{ dom_type: "check_box", id: "publish_solution" },
                                                    { dom_type: "check_box", id: "delete_solution" },
                                                    { dom_type: "check_box", id: "manage_solutions", info_message: true}
                                                  ]
                                      }]
                          }
    solution_permissions[:children].last[:children].push({ dom_type: 'check_box', id: 'solution_article_generator' }) if current_account.freddy_copilot_exception? && current_account.solution_article_generator? && FreddyConfigs.sa_generator_enabled?
    solution_permissions[:children].last[:children].push({ dom_type: 'check_box', id: 'view_manage_knowledge_cues', info_message: true }) if current_account.kbase_insights_onboard_enabled?
    solution_permissions
  end

  # *************************** Purchase Orders **************************

  PURCHASE_ORDER_SECTION = { dom_type: "label", id: "orders",
                       children:       [{ dom_type: "check_box", id: "view_purchase_orders", class: "nested",
                                          children:            [{ dom_type: "check_box", id: "create_and_edit_purchase_orders" },
                                                                { dom_type: "check_box", id: "delete_purchase_orders" }]
                                        }]
  }

  # *************************** Onboarding Requests **************************

  ONBOARDING_REQUESTS_SECTION = { dom_type: "label", id: "onboarding",
    children:       [{ dom_type: "check_box", id: "view_all_onboarding_requests" }]
  }

  # *************************** Offboarding Requests **************************

  OFFBOARDING_REQUESTS_SECTION = { dom_type: "label", id: "offboarding",
    children:       [{ dom_type: "check_box", id: "view_all_offboarding_requests" }]
  }

  # *************************** Reports **************************

  def report_section
    { dom_type: "label", id: "reports",
      children: report_permissions
    }
  end

  def report_permissions
    [].tap do |permissions|
      permissions << {dom_type: "check_box", id: "view_default_ticket_reports"} if current_account.access_default_reports?
      if current_account.view_roles_page?
        permissions << {dom_type: "check_box", id: "view_itil_advanced_reports", class: "nested",
                        children: analytics_permission}
      else
        permissions << {dom_type: "check_box", id: "view_itil_advanced_reports", feature: "freshvisuals"}
      end
      permissions << {dom_type: "check_box", id: "view_itil_change_custom_reports",
                      class: "nested", feature: "itil_custom_reporting", children:                         [{dom_type: "check_box", id: "manage_itil_change_custom_reports"},
                         {dom_type: "check_box", id: "delete_itil_change_custom_reports"}]
      } if current_account.access_default_reports?
      permissions << {dom_type: "check_box", id: "view_cmdb_custom_reports",
                      class: "nested", feature: "cmdb_custom_reporting", children:                         [{dom_type: "check_box", id: "manage_cmdb_custom_reports"},
                         {dom_type: "check_box", id: "delete_cmdb_custom_reports"}]
      } if current_account.access_default_reports?
      permissions << {dom_type: "check_box", id: "view_ticket_custom_reports",
                      class: "nested", feature: "ticket_custom_reporting", children:                         [{dom_type: "check_box", id: "manage_ticket_custom_reports"},
                         {dom_type: "check_box", id: "delete_ticket_custom_reports"}]
      } if current_account.access_default_reports?
      permissions << {dom_type: "check_box", id: "view_manage_project_task_reports", feature: "fr_project"}
    end
  end

  def analytics_permission
    privilege_arr = [
      {dom_type: "check_box", id: "analytics_view_tickets", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_tickets", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_tickets"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_problems", feature: "itil_modules", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_problems", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_problems"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_changes", feature: "itil_modules", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_changes", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_changes"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_releases", feature: "itil_modules", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_releases", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_releases"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_assets", feature: "cmdb", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_assets", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_assets"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_tasks", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_tasks", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_tasks"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_users", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_users", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_users"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_groups", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_groups", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_groups"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_departments", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_departments", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_departments"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_timesheets", feature: "timesheets", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_timesheets", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_timesheets"}]
        }]
      },
      {dom_type: "check_box", id: "analytics_view_alerts", feature: "alert_management", class: "nested", children: [
        {dom_type: "check_box", id: "analytics_edit_alerts", class: "nested", children: [
          {dom_type: "check_box", id: "analytics_manage_alerts"}]
        }]
      },
      { dom_type: 'check_box', id: 'analytics_view_orchestration', feature: 'workflow_orchestration', class: 'nested', children: [
        {dom_type: 'check_box', id: 'analytics_edit_orchestration', class: 'nested', children: [
          {dom_type: 'check_box', id: 'analytics_manage_orchestration'}]
        }]
      },
      # TODO remove exclude_for_feature check after we support virtual agent for MSP enabled accounts
      {dom_type: 'check_box', id: 'analytics_view_virtual_agent', feature: 'virtual_agent', exclude_for_feature: 'msp_plugin', class: 'nested', children: [
          {dom_type: 'check_box', id: 'analytics_edit_virtual_agent', class: 'nested', children: [
              {dom_type: 'check_box', id: 'analytics_manage_virtual_agent'}]
          }]
      },
      { dom_type: 'check_box', id: 'analytics_view_contracts', feature: 'contract', class: 'nested', children: [
        {dom_type: 'check_box', id: 'analytics_edit_contracts', class: 'nested', children: [
            {dom_type: 'check_box', id: 'analytics_manage_contracts'}]
        }]
      },
      { dom_type: 'check_box', id: 'analytics_view_purchase_orders', feature: 'purchase_order', class: 'nested', children: [
        {dom_type: 'check_box', id: 'analytics_edit_purchase_orders', class: 'nested', children: [
            {dom_type: 'check_box', id: 'analytics_manage_purchase_orders'}]
        }]
      },
      {
        dom_type: 'check_box', id: 'analytics_view_software', feature: 'cmdb', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_edit_software', class: 'nested', children: [
          {
            dom_type: 'check_box', id: 'analytics_manage_software'
          }]
        }]
      },
      { dom_type: 'check_box', id: 'analytics_view_oncall', feature: 'oncall_scheduling', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_edit_oncall', class: 'nested', children: [
          {
            dom_type: "check_box", id: 'analytics_manage_oncall'
          }]
        }]
      },
      {
        dom_type: 'check_box', id: 'analytics_view_onboarding_requests', feature: 'employee_onboarding', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_edit_onboarding_requests', class: 'nested', children: [
          {
            dom_type: 'check_box', id: 'analytics_manage_onboarding_requests'
          }]
        }]
      },
      {
        dom_type: 'check_box', id: 'analytics_view_offboarding_requests', feature: 'offboarding', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_edit_offboarding_requests', class: 'nested', children: [
          {
            dom_type: 'check_box', id: 'analytics_manage_offboarding_requests'
          }]
        }]
      }
    ]
    privilege_arr.push(shm_report_privileges) if Account.current.features_included?(:service_awareness) && Account.current.show_shm_reports?
    privilege_arr.push(kbase_reporting_privileges)
    privilege_arr.push(freddy_ai_agent) if Account.current.features_included?(:virtual_agent)
    privilege_arr.push(copilot_reporting_privileges)
    privilege_arr
  end

  def kbase_reporting_privileges
    # remove method during ERM cleanup of kbase reports and add hash to analytics_permission method
    {
      dom_type: 'check_box', id: 'analytics_view_kbase', class: 'nested', children: [
      {
        dom_type: 'check_box', id: 'analytics_edit_kbase', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_manage_kbase'
        }]
      }]
    }
  end

  def freddy_ai_agent
    {
      dom_type: 'check_box', id: 'analytics_view_freddy_ai_agent', class: 'nested', children: [
      {
        dom_type: 'check_box', id: 'analytics_edit_freddy_ai_agent', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_manage_freddy_ai_agent'
        }]
      }]
    }
  end

  def shm_report_privileges
    # remove method during ERM cleanup of shm_reports and add hash to analytics_permission method
    {
      dom_type: 'check_box', id: 'analytics_view_services', class: 'nested', feature: 'service_awareness', children: [
      {
        dom_type: 'check_box', id: 'analytics_edit_services', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_manage_services'
        }]
      }]
    }
  end

  def copilot_reporting_privileges
    # remove method during ERM cleanup of copilot reports and add hash to analytics_permission method
    {
      dom_type: 'check_box', id: 'analytics_view_copilot', class: 'nested', children: [
      {
        dom_type: 'check_box', id: 'analytics_edit_copilot', class: 'nested', children: [
        {
          dom_type: 'check_box', id: 'analytics_manage_copilot'
        }]
      }]
    }
  end

  # *************************** Admin **************************

  ADMIN_SECTION = { dom_type: "label", id: "admin",
    children:       [{ dom_type: "radio_button", id: "not_administrator",
         privilege: "0", class: "default"},

       { dom_type: "radio_button", id: "operational_admin",
         privilege: "view_admin", class: "nested",
         children: [{ dom_type: 'check_box', id: 'manage_users', class: 'nested', children:
              [{dom_type: 'check_box', id: 'assume_agent_identity'}]},
            { dom_type: "check_box", id: "manage_canned_responses" },
            { dom_type: "check_box", id: "manage_dispatch_rules" },
            { dom_type: "check_box", id: "manage_alert_workflows" },
            { dom_type: "check_box", id: "manage_supervisor_rules" },
            { dom_type: "check_box", id: "manage_scenario_automation_rules" },
            { dom_type: "check_box", id: "manage_email_settings" },
            { dom_type: "check_box", id: "manage_ticket_templates", feature: "form_templates" },
            { dom_type: "check_box", id: "manage_change_templates", feature: "form_templates" },
            { dom_type: "check_box", id: "manage_configuration_settings"},
            { dom_type: "check_box", id: "configure_financial_management", feature: "finance"},
            {dom_type: "check_box", id: "view_contacts", class: "nested", children:               [
                {dom_type: "check_box", id: "manage_contacts"},
                {dom_type: "check_box", id: "assume_contact_identity"},
                {dom_type: "check_box", id: "delete_contact"}
              ]
            },
            { dom_type: "check_box", id: "view_department", class: "nested", children:               [
                {dom_type: "check_box", id: "manage_department"},
                {dom_type: "check_box", id: "delete_department"}
              ]
            },
            { dom_type: "check_box", id: "edit_service_catalog", class: "nested", feature: "service_catalog", children: [
                {dom_type: "check_box", id: "delete_service_catalog"}
              ]
            },
            { dom_type: 'check_box', id: 'manage_change_lifecycle', class: 'nested', children:[
              { dom_type: "hidden_field", id: 'manage_status_page_maintenances', feature: 'status_page'}
            ] },
            { dom_type: "check_box", id: "manage_closure_rules"},
            { dom_type: "check_box", id: "schedule_tickets"},
            { dom_type: "check_box", id: "manage_agent_availability"},
            { dom_type: "check_box", id: "manage_status_page_configs", feature: "status_page"},
            { dom_type: "check_box", privilege: "manage_all_projects", id: "fr_manage_all_projects", feature: "fr_project"},
            { dom_type: "check_box", id: "manage_fields_and_tags" },
            { dom_type: "check_box", id: "manage_business_calendars_and_sla_policies" },
            { dom_type: "check_box", id: "manage_customer_satisfaction_surveys" },
            { dom_type: "check_box", id: "configure_gamification", feature: "gamification" },
            { dom_type: "check_box", id: "manage_sandbox", feature: "sandbox_display" },
            { dom_type: "check_box", id: "manage_credentials" },
            { dom_type: "check_box", id: "manage_audit_logs", feature: "audit_log" },
            { dom_type: "check_box", id: "configure_alert_management", feature: "alert_management" },
            { dom_type: "hidden_field", id: "configure_service_health", feature: "software_asset_management" }, {
              dom_type: "check_box", id: "view_schedules", class: "nested", feature: "oncall_scheduling", children: [
                { dom_type: "check_box", id: "manage_schedules"}
              ]
            }
          ]
       },

       { dom_type: "radio_button", id: "admin_tasks", class: "nested",
         children:            [{ dom_type: "hidden_field", id: "view_admin" },
            { dom_type: "hidden_field", id: "manage_users" },
            { dom_type: 'hidden_field', id: 'assume_agent_identity' },
            { dom_type: "hidden_field", id: "manage_canned_responses" },
            { dom_type: "hidden_field", id: "manage_dispatch_rules" },
            { dom_type: "hidden_field", id: "manage_alert_workflows" },
            { dom_type: "hidden_field", id: "manage_supervisor_rules" },
            { dom_type: "hidden_field", id: "manage_scenario_automation_rules" },
            { dom_type: "hidden_field", id: "manage_email_settings" },
            { dom_type: "hidden_field", id: "manage_ticket_templates" },
            { dom_type: "hidden_field", id: "manage_change_templates" },
            { dom_type: "hidden_field", id: "manage_configuration_settings"},
            { dom_type: "hidden_field", id: "view_contacts"},
            { dom_type: "hidden_field", id: "manage_contacts"},
            { dom_type: "hidden_field", id: "assume_contact_identity"},
            { dom_type: "hidden_field", id: "delete_contact"},
            { dom_type: "hidden_field", id: "view_department"},
            { dom_type: "hidden_field", id: "manage_department"},
            { dom_type: "hidden_field", id: "delete_department"},
            { dom_type: "hidden_field", id: "manage_cost"},
            { dom_type: "hidden_field", id: "edit_service_catalog" },
            { dom_type: "hidden_field", id: "delete_service_catalog" },
            { dom_type: "hidden_field", id: "manage_change_lifecycle"},
            { dom_type: "hidden_field", id: "manage_closure_rules"},
            { dom_type: "hidden_field", id: "schedule_tickets"},
            { dom_type: "hidden_field", id: "manage_agent_availability"},
            { dom_type: "hidden_field", id: "manage_status_page_configs", feature: "status_page"},
            { dom_type: 'hidden_field', id: 'manage_status_page_maintenances', feature: 'status_page'},
            { dom_type: "hidden_field", id: "manage_fields_and_tags"},
            { dom_type: "hidden_field", id: "manage_business_calendars_and_sla_policies"},
            { dom_type: "hidden_field", id: "manage_customer_satisfaction_surveys"},
            { dom_type: "hidden_field", id: "configure_gamification", feature: "gamification" },
            { dom_type: "hidden_field", id: "manage_sandbox", feature: "sandbox_display"},
            { dom_type: "hidden_field", id: "manage_credentials"},
            { dom_type: "hidden_field", id: "manage_audit_logs", feature: "audit_log"},
            { dom_type: "hidden_field", id: "configure_alert_management", feature: "alert_management"},
            { dom_type: "hidden_field", id: "configure_service_health", feature: "software_asset_management" },
            { dom_type: "hidden_field", id: "view_schedules", feature: "oncall_scheduling"},
            { dom_type: "hidden_field", id: "manage_schedules", feature: "oncall_scheduling"},
            { dom_type: "hidden_field", id: "override_shifts", feature: "oncall_scheduling"},
            { dom_type: "hidden_field", id: "configure_financial_management", feature: "finance"},
            { dom_type: "check_box",    id: "manage_account"}]
       }]
  }

  ADMIN_OPTIONS = %w(operational_admin admin_tasks)

  def admin_section
    admin_permissions = ADMIN_SECTION.deep_dup
    admin_permissions[:children].each do |admin|
      dom_type = admin[:id].eql?('operational_admin') ? 'check_box' : 'hidden_field'
      admin[:children].push({ dom_type: dom_type, id:"freddy_insights" }) if admin[:id].in?(ADMIN_OPTIONS) && Account.current.freddy_copilot_exception? && Account.current.freddy_insights? && FreddyConfigs.freddy_insights?
    end
    admin_permissions
  end

  def roles_names
    modules = [:tickets]
    modules.concat [:problems, :changes, :releases] if current_account.features_included?(:itil_modules)
    modules << :alerts if current_account.features_included?(:alert_management)# used in place of alert_management_enabled?
    modules << ci_type_to_asset_type('cmdb') if current_account.ham_enabled?
    modules << :contracts if current_account.features_included?(:contract)
    modules << :orders if  current_account.features_included?(:purchase_order)
    modules << :onboarding_requests if current_account.features_included?(:employee_onboarding)
    modules << :offboarding_requests if current_account.features_included?(:offboarding)
    modules << :projects if current_account.features_included?(:project)
    modules << :frprojects if current_account.features_included?(:fr_project)
    modules << :workload_management if current_account.workload_management_enabled?
    modules.concat [:announcements, :solutions, :reports, :admin]

    content = ''
    modules.each do |mod|
      content += "<li class='permission_tab'><a id='#{mod}_tab' class='show_permission'>#{t("admin.roles.scroll.#{mod}")}</a></li>"
    end
    content
  end

  def url_path
    :admin
  end

  def roles_label
    t('roles.helpnote_without_tour.agent_can')
  end

  def section
    sections_arr = [
      ticket_section, problem_section, change_section, release_section, ALERT_SECTION,
      ONCALL_SECTION, CMDB_SECTION, CONTRACT_SECTION, PROJECT_SECTION,
      ANNOUNCEMENT_SECTION, solution_section, PURCHASE_ORDER_SECTION, ONBOARDING_REQUESTS_SECTION,
      OFFBOARDING_REQUESTS_SECTION, report_section, admin_section, FR_PM_SECTION
    ]
    sections_arr.push(workload_section) if current_account.workload_management_enabled?
    sections_arr
  end

  private

  def workload_section
    { dom_type: 'label', id: 'workload', flag: 'workload_management',
      children: [{ dom_type: 'check_box', id: 'manage_group_members_workload', info_message: true},
                 { dom_type: 'check_box', id: 'manage_project_members_workload', info_message: true}
                ]
    }
  end
end
