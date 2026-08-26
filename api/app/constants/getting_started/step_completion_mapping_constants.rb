# frozen_string_literal: true
module GettingStarted
  module StepCompletionMappingConstants
    # =============================================================================
    # STEP COMPLETION MAPPING CONSTANTS
    # =============================================================================
    # These constants define which onboarding steps should be marked as completed
    # when specific controller actions are performed. The mappings are organized by:
    # - Common mappings: Shared between ITSM and MSP account types
    # - ITSM-specific: Only applicable to ITSM accounts
    # - MSP-specific: Only applicable to MSP accounts
    #
    # Structure: 'controller#action' => [{ step_name: '', category: '', sub_category: '' }]
    # =============================================================================

    # These mappings are shared between both ITSM and MSP account types.
    COMMON_STEP_COMPLETION_MAPPING = {
      'api_agents#create_bulk_agents_in_workspace': [
        { step_name: 'invite_agents', category: 'onboarding' }
      ],
      'getting_started/account_onboarding#change_helpdesk_url': [
        { step_name: 'setup_portal', category: 'onboarding' }
      ],

      'ticket/tickets#create': [
        { step_name: 'create_ticket', category: 'recommended_features', sub_category: 'ticketing' }
      ],
      'ticket/tickets#update': [
        { step_name: 'resolve_ticket', category: 'recommended_features', sub_category: 'ticketing' }
      ],
      'ticket/tickets#close': [
        { step_name: 'resolve_ticket', category: 'recommended_features', sub_category: 'ticketing' }
      ],
      'ticket/tickets#quick_action': [
        { step_name: 'resolve_ticket', category: 'recommended_features', sub_category: 'ticketing' }
      ],
      'ticket/bulk_ticket_actions#update_multiple': [
        { step_name: 'resolve_ticket', category: 'recommended_features', sub_category: 'ticketing' }
      ],

      'solution/articles_v2#create': [
        { step_name: 'create_article', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/ticket_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/task_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'ticket_fields#update': [
        { step_name: 'create_custom_fields', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ]
    }.with_indifferent_access.deep_freeze

    # These mappings are specific to ITSM accounts
    ITSM_SPECIFIC_MAPPING = {
      'admin/email_configs#update': [
        { step_name: 'setup_email', category: 'onboarding' },
        { step_name: 'setup_email_channel', category: 'recommended_features', sub_category: 'esm', 'secondary_workspace': true }
      ],
      'admin/email_configs#create': [
        { step_name: 'setup_email', category: 'onboarding' },
        { step_name: 'setup_email_channel', category: 'recommended_features', sub_category: 'esm', 'secondary_workspace': true }
      ],

      'admin/release_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/problem_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/change_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/alert_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/asset_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'admin/application_user_workflows#create': [
        { step_name: 'automate_ticket_resolution', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],

      'cmdb/items#create': [
        { step_name: 'create_asset', category: 'recommended_features', sub_category: 'asset_management' }
      ],
      'software/applications#create': [
        { step_name: 'create_software_asset', category: 'recommended_features', sub_category: 'asset_management' }
      ],
      'itil/scan_agents_ui#index': [
        { step_name: 'automate_asset_discovery', category: 'recommended_features', sub_category: 'asset_management' }
      ],

      'change/changes#create': [
        { step_name: 'create_change', category: 'recommended_features', sub_category: 'change_management' }
      ],
      'itil/cabs#create': [
        { step_name: 'setup_cab', category: 'recommended_features', sub_category: 'change_management' }
      ],
      'change/tickets#associate': [
        { step_name: 'associate_change', category: 'recommended_features', sub_category: 'change_management' }
      ],

      'admin/workspaces#create': [
        { step_name: 'create_workspace', category: 'recommended_features', sub_category: 'esm' }
      ],
      'ticket/request_items#create': [
        { step_name: 'raise_sr', category: 'recommended_features', sub_category: 'esm' }
      ],
      'document_generator/templates#create': [
        { step_name: 'create_doc_template', category: 'recommended_features', sub_category: 'doc_management' }
      ],
      'accounts#update_portal_preference': [
        { step_name: 'customize_agent_portal', category: 'onboarding' }
      ]
    }.with_indifferent_access.deep_freeze

    # These mappings are specific only to ESM accounts
    ESM_SPECIFIC_MAPPING = {
      'itil/analytic_reports#analytics': [
        { step_name: 'create_ticket_report', category: 'recommended_features', sub_category: 'helpdesk_management' }
      ],
      'dashboard/board#show': [
        { step_name: 'view_ticket_dashboard', category: 'recommended_features', sub_category: 'ticketing' }
      ]
    }.with_indifferent_access.deep_freeze

    # These mappings are specific to MSP accounts
    MSP_SPECIFIC_MAPPING = {
      'admin/email_configs#update': [
        { step_name: 'setup_email', category: 'onboarding' }
      ],
      'admin/email_configs#create': [
        { step_name: 'setup_email', category: 'onboarding' }
      ],

      'itil/multiple_portals#create': [
        { step_name: 'setup_portal', category: 'onboarding' }
      ],
      'itil/multiple_portals#update': [
        { step_name: 'setup_portal', category: 'onboarding' }
      ],
      'portal_versions#draft': [
        { step_name: 'setup_portal', category: 'onboarding' }
      ],
      'portal_versions#publish': [
        { step_name: 'setup_portal', category: 'onboarding' }
      ],
      'admin/workspaces#create': [
        { step_name: 'create_workspace', category: 'onboarding' }
      ]
    }.with_indifferent_access.deep_freeze

    ITSM_STEP_COMPLETION_MAPPING = COMMON_STEP_COMPLETION_MAPPING.merge(ITSM_SPECIFIC_MAPPING).deep_freeze
    ESM_STEP_COMPLETION_MAPPING = COMMON_STEP_COMPLETION_MAPPING.merge(ITSM_SPECIFIC_MAPPING)
                                                                .merge(ESM_SPECIFIC_MAPPING)
                                                                .deep_freeze
    MSP_STEP_COMPLETION_MAPPING = COMMON_STEP_COMPLETION_MAPPING.merge(MSP_SPECIFIC_MAPPING).deep_freeze
  end
end
