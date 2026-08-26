class FreshdeskSpec

  XssTests = [
    "spec/lib/xss_spec.rb"
  ]

  ModelTests = [
    "spec/models/helpdesk/agent_spec.rb",
    "spec/models/helpdesk/group_spec.rb",
    "spec/models/itil/department_spec.rb",
    'spec/models/helpdesk/agent_group_spec.rb',
    "spec/models/helpdesk/mysql_note_spec.rb",
    "spec/models/helpdesk/mysql_ticket_spec.rb",
    'spec/models/helpdesk/ticket_field_spec.rb',
    'spec/models/itil/itil_subscription_spec.rb',
    'spec/models/itil/collab_spec.rb',
    'components/sla/spec/models/helpdesk/sla_detail_spec.rb',
    'components/service_bot/spec/models/servicebot_mapping_spec.rb',
    'components/sla/spec/models/helpdesk/sla_policy_spec.rb',
    'components/sla/spec/app/models/helpdesk/sla_policy/audit_helper_spec.rb',
    'components/asset/spec/model/cmdb/filters/custom_asset_filter_spec.rb',
    'spec/models/itil/probe_spec.rb'
  ]

  EmailTests = [ 
    "spec/lib/*_email_spec.rb", 
    "spec/lib/email_commands_spec.rb",
    "spec/controllers/email_controller_spec.rb"
  ]

  IntegrationTests = [ 
    "spec/controllers/integrations/gmail_gadgets_controller_spec.rb", 
    "spec/controllers/integrations/google_accounts_controller_spec.rb",
    "spec/controllers/integrations/logmein_controller_spec.rb",
    "spec/controllers/integrations/jira_issue_controller_spec.rb",
    "spec/controllers/integrations/applications_controller_spec.rb",
    "spec/controllers/widgets/feedback_widgets_controller_spec.rb",
    "spec/controllers/sso_controller_spec.rb",
    "spec/controllers/authorizations_controller_spec.rb",
    "spec/controllers/integrations/http_request_proxy_controller_spec.rb",
    "spec/controllers/integrations/installed_applications_controller_spec.rb",
    "spec/controllers/integrations/oauth_util_controller_spec.rb",
    "spec/controllers/integrations/user_credentials_controller_spec.rb",
    "spec/controllers/google_login_controller_spec.rb",
    "spec/controllers/google_signup_controller_spec.rb",
    "spec/controllers/integrations/integrated_resources_controller_spec.rb",
    "spec/controllers/api_webhooks_controller_spec.rb",
    "spec/lib/integrations/survey_monkey_spec.rb",
    "spec/controllers/integrations/cti/customer_details_controller_spec.rb",
    "spec/controllers/integrations/pagerduty_controller_spec.rb",
    "spec/controllers/integrations/adapter_controller_spec.rb",
    'spec/tasks/task_custom_field_sidekiq_spec.rb',
    'spec/tasks/task_esm_custom_field_spec.rb'
  ]

  APITests = [ 
    "spec/controllers/api/json/**/*_spec.rb",
    "spec/controllers/api/xml/**/*_spec.rb"
  ]

  SolutionTests = [
    "spec/controllers/support/articles_controller_spec.rb",
    "spec/controllers/support/solutions_controller_spec.rb",
    "spec/controllers/support/folders_controller_spec.rb",
    "spec/controllers/helpdesk/solution_articles_controller_spec.rb",
    "spec/controllers/helpdesk/solution_folders_controller_spec.rb",
    "spec/controllers/helpdesk/solution_categories_controller_spec.rb"
  ]

  HelpdeskTests = [ 
    "spec/controllers/accounts_controller_spec.rb",
    "spec/controllers/home_controller_spec.rb",
    "spec/controllers/account_configurations_controller_spec.rb",
    "spec/controllers/agents_controller_spec.rb",
    "spec/controllers/groups_controller_spec.rb",
    "spec/controllers/contacts_controller_spec.rb",
    "spec/controllers/contact_merge_controller_spec.rb",
    "spec/controllers/users_controller_spec.rb",
    "spec/controllers/users_controller_evaluate_br_conditions_spec.rb",
    "spec/controllers/multiple_user_email_controller_spec.rb",
    "spec/controllers/activations_controller_spec.rb",
    "spec/controllers/customers_controller_spec.rb",
    "spec/controllers/companies_controller_spec.rb",
    "spec/controllers/profiles_controller_spec.rb",
    "spec/controllers/ticket_fields_controller_spec.rb",
    "spec/controllers/admin/contact_fields_controller_spec.rb",
    "spec/controllers/password_resets_controller_spec.rb",
    "spec/controllers/helpdesk/*_spec.rb",
    "spec/controllers/helpdesk/canned_responses/*_spec.rb",
    "spec/controllers/admin/**/*_spec.rb",
    "spec/controllers/support/**/*_spec.rb",
    "spec/controllers/negative/**/*_spec.rb",
    "spec/controllers/wf_filters_controller_spec.rb",
    "spec/controllers/domain_search_controller_spec.rb",
    "spec/controllers/rabbit_mq_controller_spec.rb",
    "spec/controllers/fdadmin/accounts_controller_spec.rb",
    "spec/controllers/fdadmin/account_tools_controller_spec.rb",
    "spec/models/helpdesk/mysql_*_spec.rb",
    "spec/models/va_rule_spec.rb",
    "spec/lib/webhook_helper_methods_spec.rb",
    "spec/lib/cache/memcache/workspace_spec.rb",
    "spec/controllers/notification/product_notification_controller_spec.rb",
    "spec/lib/zen_import_redis_spec.rb",
    "spec/lib/detect_user_language_spec.rb",
    "spec/lib/contacts_import_worker_spec.rb",
    "spec/controllers/solution_uploaded_images_controller_spec.rb",
    "spec/controllers/contact_import_controller_spec.rb",
    "spec/models/flexifield_spec.rb",
    "spec/lib/middleware/api_throttler_spec.rb",
    "spec/lib/middleware/health_check_spec.rb",
    "spec/controllers/admin/supervisor_rules_controller_spec.rb",
    "spec/lib/helpdesk_system_spec.rb"
  ]

  MiddlewareSpecs = [
    "spec/lib/middleware/trusted_ip_spec.rb"
  ]

  BillingTests = [
    "spec/controllers/subscriptions_controller_spec.rb",
    "spec/controllers/admin/day_passes_controller_spec.rb"
  ]       

  FunctionalTests = [
    "spec/lib/gamification/quests/ticket_quest_spec.rb",
    "spec/lib/gamification/quests/process_solution_quests_spec.rb",
    "spec/lib/gamification/quests/process_topic_quests_spec.rb",
    "spec/lib/gamification/quests/process_post_quests_spec.rb",
    "spec/lib/gamification/scores/ticket_and_agent_score_spec.rb"
  ]

  MobileAppTests = [
    "spec/controllers/mobile/*_spec.rb"
  ]

    
  UnitTests = [ APITests, BillingTests, EmailTests, FunctionalTests,
                HelpdeskTests, IntegrationTests, MiddlewareSpecs, MobileAppTests, ModelTests, 
                XssTests ]
  UnitTests.flatten!.uniq!

  AllTests = [UnitTests,ModelTests,EmailTests, IntegrationTests]
  AllTests.flatten!.uniq!

  def self.namespace_tasks
    {   :helpdesk =>  { :tasks => [
            { :all => { :description => "Runs all helpdesk tests", :files => HelpdeskTests } } ] },
        :unit_tests => { :tasks => [
            { :all => { :description => "Running all integration tests", :files => UnitTests, :reset => true } } ] },
        :community_tests => { :tasks => [
            { :all => { :description => "Running all community tests", :files => SolutionTests, :reset => true } } ] },
        :email_tests => { :tasks => [
            { :all => { :description => "Running all email tests", :files => EmailTests, :reset => true } } ] },
        :integrations => { :tasks => [
            { :all => { :description => "Running all freshdesk integrations tests", :files => IntegrationTests } } ] },
        :mobile => { :tasks => [
            { :all => { :description => "Running all Mobile app tests", :files => MobileAppTests } } ] },
        :api => { :tasks => [
            { :all => { :description => "Running all api tests", :files => APITests } } ] },
        :all => { :tasks => [
            { :tests => { :description => "Running all the tests", :files => AllTests } },
            { :model => { :files => ModelTests } } ] }
    }
  end

  def self.tasks
    tasks_op = [:models, :controllers, :views, :helpers, :lib, :integration, :workers].inject({}) do |hash, element|
      hash[element] = { :description => "Run the code examples in spec/#{element}", :files => "spec/#{element}/**/*_spec.rb" }
      hash
    end
    tasks_op[:all] = { description: 'Run the code examples in spec controllers and workers', files: [
      'spec/lib/support_onboarding_methods_spec.rb', 'spec/controllers/**/*_spec.rb', 'spec/workers/**/*_spec.rb', 'spec/mailers/**/*_spec.rb', 'spec/app/virtual_agent/**/*.rb',
      'spec/app/blueprints/**/*_spec.rb', 'spec/app/workers/subscription/*_spec.rb', 'spec/lib/central/**/**/*_spec.rb', 'spec/app/blueprints/*_spec.rb',
      'spec/lib/sandbox/*_spec.rb', 'spec/lib/audit_log/transformers/base_spec.rb', 'spec/lib/audit_log/transformers/agent_spec.rb', 'spec/lib/audit_log/transformers/subscription_spec.rb', 'spec/lib/audit_log/transformers/user_spec.rb', 'spec/lib/audit_log/transformers/group_spec.rb', 'spec/lib/enrichment/activity_services/*_spec.rb',
      'spec/lib/va/**/*_spec.rb', 'spec/lib/va/handlers/nested_field_spec.rb', 'spec/lib/helpdesk/*_spec.rb',
      'spec/lib/integration_services/**/*_spec.rb', 'spec/lib/integrations/oauth_helper_spec.rb', 'spec/lib/integrations/attachments_helper_spec.rb', 'spec/lib/integrations/integration_operations_handler_spec.rb',
      'spec/lib/form_service/*_spec.rb', 'spec/lib/workflow/controller_methods_spec.rb', 'spec/lib/workflow/scheduled/condition_builder_methods_spec.rb', 'spec/lib/workflow/functional_data_util_spec.rb', 'spec/lib/workflow/functional_nodes_util_spec.rb', 'spec/lib/data_version/*_spec.rb', 'spec/lib/workflow/sample_workflow_seeder_spec.rb',
      'spec/lib/ml_ticket_filed_suggester_spec.rb', 'spec/lib/sandbox/**/*_spec.rb', 'spec/lib/business_rules/*_spec.rb', 'spec/lib/middleware/fd_api_throttler_spec.rb',
      'spec/helpers/schedules_helper_spec.rb', 'spec/lib/public_business_objects_controller_helper_spec.rb', 'spec/app/drops/**/*_spec.rb',
      'spec/models/helpdesk/group_spec.rb', 'spec/models/helpdesk/tag_spec.rb', 'spec/models/subscription/subscription_spec.rb', 'spec/lib/support/**/*_spec.rb', 'spec/helpers/admin/*_spec.rb', 'spec/helpers/cmdb/*_spec.rb', 'spec/lib/lookup_fields/*_spec.rb', 'spec/helpers/admin/*_spec.rb', 'spec/lib/catalog/*_spec.rb', 'spec/lib/mobile/ticket_spec.rb', 'spec/lib/sandbox/credentials_transformer_spec.rb', 'spec/lib/sandbox/config_transformer_spec.rb', 'spec/lib/sandbox/decorator/catalog_item_template_spec.rb', 'spec/lib/sandbox/decorator/document_template_spec.rb',
      'spec/lib/drop_feature_data_methods_spec.rb', 'spec/lib/business_rules/helper/*_spec.rb', 'spec/lib/business_rules/executor/*_spec.rb', 'spec/lib/agent_availability_util_spec.rb', 'spec/lib/account_cancel_methods_spec.rb', 'spec/lib/account_iterator_spec.rb', 'spec/lib/migration_templates/tenant_iterator_spec.rb', 'spec/models/va_rule_spec.rb',
      'spec/lib/explore_plan/**/*_spec.rb', 'spec/models/explore_plan_spec.rb', 'spec/models/explore_plan/**/*_spec.rb',
      'spec/workers/explore_plan/**/*_spec.rb', 'spec/mailers/survey_preview_spec.rb', 'spec/models/address_spec.rb', 'spec/models/email_notification_spec.rb', 'spec/lib/billing/*_spec.rb', 'spec/lib/middleware/api_throttler_spec.rb', 'spec/models/features/*_feature_spec.rb', 'spec/lib/email_commands_spec.rb', 'spec/models/subscription_spec.rb', 'spec/lib/sidekiq_constraint_spec.rb', 'spec/lib/email/antispam/email_service_email_verifier_spec.rb', 'spec/app/models/email_config_spec.rb', 'spec/models/ticket_field_methods_spec.rb', 'spec/lib/api_br_request_item_helper_spec.rb', 'spec/drops/**/*_spec.rb', 'spec/mailers/*_spec.rb',
      'spec/lib/audit_log/transformers/workspace_spec.rb', 'spec/views/**/*_spec.rb', 'spec/lib/account_additional_settings/flags_spec.rb', 'spec/lib/collaboration/account_spec.rb', 'spec/lib/middleware/trusted_ip_spec.rb', 'spec/lib/parse_util_spec.rb', 'spec/lib/freshdesk_core/*_spec.rb', 'spec/lib/handler/*_spec.rb', 'spec/models/itil/itil_subscription_spec.rb', 'spec/lib/automation_controller_methods_spec.rb', 'spec/lib/portal/**/*_spec.rb', 'spec/lib/roles_common_helper_spec.rb', 'spec/app/services/*_spec.rb', 'spec/app/services/**/*_spec.rb', 'spec/models/subscription/addon_mapping_spec.rb', 'spec/lib/middleware/sidekiq/client/*_spec.rb', 'spec/lib/middleware/sidekiq/server/*_spec.rb', 'spec/lib/middleware/shoryuken/server/*_spec.rb', 'spec/lib/resque/*_spec.rb', 'spec/models/workspace/*_spec.rb',
      'spec/models/itil/change_field_spec.rb', 'spec/models/state_machine/state_flow_spec.rb', 'spec/lib/users/activator_spec.rb', 'spec/models/user_workspace_spec.rb', 'spec/lib/mobile/itil_helper_spec.rb', 'spec/lib/workspace/*_spec.rb', 'spec/lib/workspace/**/*_spec.rb', 'spec/lib/incoming_email_handler_spec.rb', 'spec/lib/incoming_email_handler_attachment_spec.rb', 'spec/lib/service_bot/msteams/buttons_helper_spec.rb', 'spec/lib/custom_field_value_spec.rb', 'spec/lib/import/**/*_spec.rb', 'spec/lib/import/*_spec.rb',
      'spec/helpers/support/changes_helper_spec.rb', 'spec/reports/**/*_spec.rb', 'spec/models/user_spec.rb', 'spec/lib/agents/permission_methods_spec.rb', 'spec/lib/workflow/node_limit_spec.rb', 'spec/app/helpers/application_helper_spec.rb', 'spec/lib/cache/memcache/*_spec.rb', 'spec/lib/csp_helper_spec.rb',
      'spec/requests/**/*_spec.rb', 'spec/lib/channel/**/*_spec.rb', 'spec/lib/service_objects/**/*_spec.rb', 'spec/models/itil/status_spec.rb', 'spec/models/business_calendar_spec.rb', 'spec/models/account_spec.rb',
      'spec/lib/freddy/**/*_spec.rb',
      'spec/controllers/itil/requester_groups_controller_spec.rb',
      'spec/lib/itil/**/*_spec.rb',
      'spec/api/app/**/*_spec.rb',
      'spec/lib/kairos_wrapper_spec.rb',
      'spec/api/unit/validations/rts_validation_spec.rb',
      'spec/api/unit/validations/itil/api_planning_fields_validation_spec.rb',
      'spec/lib/util/*_spec.rb', 'spec/lib/marketplace/*_spec.rb',
      'spec/lib/freddy/generative_ai/*_spec.rb',
      'spec/lib/rts/*_spec.rb',
      'spec/lib/utils/utf8/*_spec.rb',
      'spec/helpers/helpdesk/*_spec.rb',
      'spec/drop/**/*_spec.rb',
      'spec/lib/workers/**/*_spec.rb',
      "spec/lib/helpdesk/utils/locale_methods_spec.rb",
      'spec/lib/account_signup/*_spec.rb',
      'spec/lib/integrations/msteams/bot_messenger_spec.rb',
      'spec/lib/analytics/**/*_spec.rb',
      'spec/api/unit/auth_helper_spec.rb',
      'spec/lib/retryable_spec.rb',
      'spec/lib/time_helper_methods_spec.rb',
      'spec/app/blueprints/survey_result_blueprint_spec.rb',
      'spec/app/blueprints/survey_blueprint_spec.rb',
      'spec/app/blueprints/change_business_rule_transformer_spec.rb',
      'spec/app/blueprints/day_pass_usage_blueprint_spec.rb',
      'spec/app/blueprints/day_pass_purchase_blueprint_spec.rb',
      'spec/app/models/survey_result_spec.rb',
      'spec/api/unit/validators/array_member_validator_spec.rb',
      'spec/lib/custom_translate_spec.rb',
      'spec/lib/file_generator/*_spec.rb',
      'spec/lib/freshchat/**/*_spec.rb',
      'spec/app/workers/account_signup/*',
      'spec/app/workers/export/*_spec.rb',
      'spec/lib/back_to_work/*_spec.rb',
      'spec/lib/solution/*_spec.rb',
      'spec/lib/freddy_suggester_configs_spec.rb',
      'spec/api/app/validations/freddy_configs_validation_spec.rb',
      'spec/lib/freddy_configs_spec.rb',
      'spec/lib/freshchat_helper_spec.rb',
      "spec/lib/interstellar/payload_builder_spec.rb",
      'spec/lib/interstellar/integration_spec.rb',
      'spec/lib/helpdesk/services/*_spec.rb',
      'spec/api/unit/fs_api_authenticator_spec.rb',
      'spec/lib/faraday_middleware/oauth2_refresh_spec.rb',
      'spec/lib/sharepoint/**/*_spec.rb',
      'spec/lib/federated_search/**/*_spec.rb',
      'spec/app/models/portal/**/*_spec.rb',
      'spec/lib/search/article_query_builder_spec.rb',
      'spec/lib/itil/business_object/helpers_spec.rb',
      'spec/lib/cache/instance_management/configuration_cache_store_spec.rb',
      'components/onboarding/spec/models/onboarding/custom_request_filter_spec.rb',
      'spec/lib/search/user_search_spec.rb',
      'spec/api/app/helpers/oauth_helper_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/agent_group_configuration_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/document_template_configuration_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/requester_group_configuration_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/workspace_configuration_spec.rb',
      'spec/app/blueprints/release_ola_policy_transformer_spec.rb',
      'spec/components/instance_management/lib/instance_management/modules/account_additional_configuration_spec.rb',
      'spec/components/instance_management/lib/modules/account_additional_configuration_spec.rb',
      'spec/lib/freshid/v2/migration_helper_spec.rb',
      'spec/lib/sandbox/**/*_spec.rb',
      'spec/lib/sandbox/helper/freshid_migration_helper_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/workspace_permission_configuration_spec.rb',
      'components/csat/spec/services/csat/survey_sandbox_service_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/survey_trigger_configuration_spec.rb',
      'spec/app/blueprints/change_ola_policy_transformer_spec.rb',
      'spec/app/blueprints/lego_field_transformer_spec.rb',
      'spec/lib/sandbox/transformer/contact_field_transformer_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/concerns/workflow_node_import_concern_spec.rb',
      'components/instance_management/spec/workers/co_records_csv_worker_spec.rb',
      'spec/lib/activities_log/transformers/workflow_transformer_spec.rb',
      'spec/lib/sandbox/wf_copyable_lists_helper_spec.rb',
      'spec/lib/sandbox/lego/utils_spec.rb',
      'spec/lib/sandbox/transformer/business_rule_transformer_spec.rb',
      'spec/lib/sandbox/transformer/business_calendar_transformer_spec.rb',
      'spec/lib/sandbox/lego/sync_handler_spec.rb',
      'spec/app/blueprints/ittask_event_workflow_transformer_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/concerns/business_rule_import_concern_spec.rb',
      'components/instance_management/spec/lib/instance_management/modules/concerns/business_rule_export_concern_spec.rb',
      'components/instance_management/spec/model/concerns/workflow_node_export_concern_spec.rb',
      'spec/lib/sandbox/decorator/business_object_template_spec.rb',
      'spec/lib/sandbox/lego/import_handler_spec.rb',
      'spec/lib/sandbox/transformer/business_object_transformer_spec.rb',
      'spec/lib/sandbox/lego/utils_spec.rb',
      'spec/lib/workspace_privileges/acl/workspace_privilege_model_helper_spec.rb',
      'spec/lib/freddy/freddy_copilot_metrics_concern_spec.rb',
      'spec/lib/copilot/metrics_spec.rb',
      'spec/lib/copilot/auto_translate_metrics_handler_spec.rb',
      'spec/lib/freddy/instrumentation/analytics_view_tickets_privilege_metric_sender_spec.rb',
      'spec/lib/freddy/instrumentation/freddy_insight_privilege_metric_sender_spec.rb',
      'spec/lib/freddy/instrumentation/kb_insights_handler_spec.rb'
    ]}

    tasks_op[:ticket] = { description: 'Run the code examples for Ticket component specs', files: ['components/ticket/spec/**/**/*_spec.rb', 'components/ticket/spec/controllers/**/**/*_spec.rb', 'components/ticket/spec/controllers/**/*_spec.rb', 'components/ticket/spec/lib/ticket/body_attributes_spec.rb'] }
    tasks_op[:itil] = { description: 'Run the code examples for PCR & Itil components specs', files: ['components/problem/spec/**/**/*_spec.rb', 'components/problem/spec/**/**/**/**/*_spec.rb', 'components/change/spec/**/**/*_spec.rb', 'components/release/spec/**/**/*_spec.rb', 'components/itil/spec/**/**/*_spec.rb', 'components/task/spec/**/**/*_spec.rb'] }
    tasks_op[:multi_lingual] = { description: 'Run the code examples for MultiLingual specs', files: ['components/multi_lingual/spec/**/**/*_spec.rb'] }
    tasks_op[:central] = { description: 'Run the code examples for central specs', files: [
      'spec/lib/freshpipe_services/push_to_central_spec.rb', 'components/cmdb/spec/lib/cmdb/application_installation_destroy_helper_spec.rb',
      'spec/lib/workflow/workflow_methods_spec.rb', 'spec/controllers/concerns/around_replica_extension_spec.rb', 'spec/controllers/concerns/inline_attachments_concern_spec.rb', 'spec/lib/reads_to_slave_spec.rb', 'spec/controllers/admin/email_configs_controller_spec.rb', 'spec/controllers/application_controller_spec.rb', 'spec/workers/email_delivery_spec.rb'
    ] }
    tasks_op[:freshid] = { description: 'Run the freshid examples', files: ['spec/controllers/accounts_controller_spec.rb', 'spec/controllers/integrations/installed_applications_controller_spec.rb', 'spec/controllers/support/v2/profiles_controller_spec.rb', 'spec/models/itil/user_spec.rb', 'spec/lib/users/controller_method_spec.rb', 'spec/controllers/itil/msp_freshid_controller_spec.rb', 'spec/controllers/api/json/itil_requesters_api_spec.rb', 'spec/controllers/agents_controller_spec.rb', 'spec/lib/freshid/v2/event_processor_extensions_spec.rb', 'spec/lib/freshid/controller_methods_spec.rb', 'spec/models/user_role_spec.rb', 'spec/models/itil/workspace_user_spec.rb', 'spec/models/role_spec.rb'] }
    tasks_op[:activities_log] = { description: 'Run the code examples for activity log specs', files: ['spec/lib/activities_log/transformers/*_spec.rb', 'spec/lib/audit_log/transformers/change_spec.rb', 'spec/lib/activities_log/transformers/action_nodes_transformer_spec.rb', 'spec/lib/activities_log/transformers/event_nodes_transformer_spec.rb', 'spec/lib/activities_log/transformers/condition_nodes_transformer_spec.rb'] }
    tasks_op[:cmdb] = { description: 'Run the code examples for cmdb, software, asset, contract, pom component specs', files: ['components/cmdb/spec/controllers/**/*_spec.rb', 'components/cmdb/spec/workers/**/*_spec.rb', 'components/cmdb/spec/services/**/*_spec.rb', 'components/cmdb/spec/mailers/**/*_spec.rb', 'components/software/spec/**/**/*_spec.rb', 'components/asset/spec/**/**/*_spec.rb', 'components/contract/spec/**/**/*_spec.rb', 'components/pom/spec/**/**/*_spec.rb', 'spec/lib/integrations/chrome_os_discovery_spec.rb', 'spec/lib/integrations/jamf_connector_spec.rb', 'components/asset/spec/model/assignment_histories_concern_spec.rb', 'components/cmdb/spec/lib/cmdb/client/cloud_ci_service_spec.rb', 'components/cmdb/spec/lib/cmdb/client/device_info_provider_spec.rb', 'spec/lib/audit_log/transformers/contract_type_spec.rb'] }
    tasks_op[:components] = { description: 'Run the code examples for ams, status page, dashboard, solution, workload component communication, service catalog, sla, devops specs', files: ['components/ams/spec/**/**/*_spec.rb', 'components/status_page/spec/**/**/*_spec.rb', 'components/ocs/spec/**/**/*_spec.rb', 'components/dashboard/spec/**/**/*_spec.rb', 'components/solution/spec/**/**/*_spec.rb', 'components/workload/spec/**/**/*_spec.rb', 'components/communication/spec/**/**/*_spec.rb', 'components/offboarding/spec/**/**/*_spec.rb', 'components/journeys/spec/**/**/*_spec.rb', 'components/onboarding/spec/**/**/*_spec.rb', 'components/document_generator/spec/**/**/*_spec.rb', 'components/instance_management/spec/**/**/*_spec.rb', 'components/instance_management/spec/**/**/**/**/*_spec.rb', 'components/instance_management/spec/**/**/**/*_spec.rb', 'components/service_catalog/spec/**/**/*_spec.rb',
                                                                                                                                                                       'components/sla/spec/**/**/**/*_spec.rb', 'components/sla/spec/**/**/*_spec.rb', 'components/sla/spec/**/*_spec.rb', 'components/workflow_service/spec/**/**/*_spec.rb', 'components/devops_platform/spec/**/**/*_spec.rb', 'components/service_bot/spec/**/**/**/*_spec.rb', 'components/service_bot/spec/**/**/*_spec.rb', 'components/multi_lingual/spec/**/**/*_spec.rb', 'components/service_catalog/spec/services/service_catalog/translations/*_spec.rb' ] }
    tasks_op[:asset_loader] = { description: 'Run the code examples for ember asset loader from legacy, isolated to parallelise npm tasks', files: ['spec/lib/asset_loader_spec.rb'] }
    tasks_op[:billing] = { description: 'Run the code examples for billing component', files: ['components/billing/spec/**/**/*_spec.rb', 'components/billing/spec/lib/billing/**/*_spec.rb', 'components/billing/spec/lib/billing/handler/entities/*_spec.rb', 'components/billing/spec/workers/billing/*_spec.rb', 'components/billing/spec/models/*_spec.rb', 'components/billing/spec/blueprints/*_spec.rb', 'components/billing/spec/validations/**/**/**/*_spec.rb'] }
    tasks_op[:api_v2] = {
      description: 'API v2 specs run here',
      files: ['spec/api/controllers/**/*_spec.rb', 'spec/api/controllers/*_spec.rb' ]
    }
    tasks_op[:admin_workflows_controller] = {description: 'Run the specs for admin workflows controller', files: ['spec/controllers/admin/*_workflows_controller_spec.rb'] }
    tasks_op[:large_specs1] = {description: 'Run the large specs in separate container', files: ['components/task/spec/controllers/ticket/tasks_controller_spec.rb'] }
    tasks_op[:large_specs2] = {description: 'Run the large specs in separate container', files: ['components/ticket/spec/controllers/helpdesk/tickets_controller_spec.rb', 'components/ticket/spec/controllers/ticket/request_items_controller_spec.rb', 'components/ticket/spec/models/helpdesk/ticket_spec.rb', 'components/ticket/spec/controllers/itil/tickets_controller_spec.rb'] }
    containers = YAML.load_file('spec/containers_with_specs.yml')
    containers.each do|container_name, specs|
      tasks_op[container_name] = {description: "Run the specs in #{container_name}", files: specs['specs'] }
      tasks_op[container_name]['exclude'] = specs['exclude'] ? specs['exclude'] : []
    end
    tasks_op
  end

  def self.exclusion
    []
  end
end
