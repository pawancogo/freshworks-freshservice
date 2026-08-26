# frozen_string_literal: true
Helpkit::Application.routes.draw do

  # custom_engines start here

  mount Solution::Engine => '/', as: :solution_engine
  mount Pom::Engine => '/', as: :pom_engine
  mount Ams::Engine => '/', as: :ams_engine
  mount Dashboard::Engine => '/', as: :dashboard_engine
  mount Problem::Engine => '/', as: :problem_engine
  mount Change::Engine => '/', as: :change_engine
  mount Release::Engine => '/', as: :release_engine
  mount Itil::Engine => '/', as: :itil_engine
  mount Asset::Engine => '/', as: :asset_engine
  mount Contract::Engine => '/', as: :contract_engine
  mount Software::Engine => '/', as: :software_engine
  mount Cmdb::Engine => '/', as: :cmdb_engine
  mount Ticket::Engine => '/', as: :ticket_engine
  mount Workload::Engine => '/', as: :workload_engine
  mount Billing::Engine => '/', as: :billing_engine
  mount Ocs::Engine => '/', as: :ocs_engine
  mount ServiceCatalog::Engine => '/', as: :service_catalog_engine
  mount Communication::Engine => '/', as: :communication_engine
  mount StatusPage::Engine => '/', as: :status_page_engine
  mount Offboarding::Engine => '/', as: :offboarding_engine
  mount Task::Engine => '/', as: :task_engine
  mount Workato::Engine => '/', as: :workato_engine
  mount DocumentGenerator::Engine => '/', as: :document_generator_engine
  mount InstanceManagement::Engine => '/', as: :instance_management_engine
  mount Sla::Engine => '/', as: :sla_engine
  mount Onboarding::Engine => '/', as: :onboarding_engine

  mount WorkflowService::Engine => '/', as: :workflow_service_engine
  mount DevopsPlatform::Engine => '/', as: :devops_platform_engine
  mount ItilWebhook::Engine => '/', as: :itil_webhook_engine
  mount Support::Engine => '/', as: :support_engine
  mount ServiceBot::Engine => '/', as: :service_bot_engine
  mount Csat::Engine => '/', as: :csat_engine
  mount UserFeedback::Engine => '/', as: :user_feedback_engine
  mount MultiLingual::Engine => '/', as: :multi_lingual_engine
  mount TimeOff::Engine => '/', as: :time_off_engine
  mount SandboxSdk::Engine => '/', as: :sandbox_management
  mount ReferenceForm::Engine => '/', as: :reference_form_engine
  mount Itam::Engine => '/', as: :itam_engine
  mount Journeys::Engine => '/', as: :journeys_engine
  mount IntelligentAssignment::Engine => '/', as: :intelligent_assignment_engine
  mount BulkImport::Engine => '/', as: :bulk_import_engine
  mount ItilBusinessRule::Engine => '/', as: :itil_business_rule_engine
  mount SkillCore::Engine => '/', as: :skill_core_engine
  mount Entity::Engine => '/', as: :entity_engine
  mount RiskProfiles::Engine => '/', as: :risk_profiles_engine
  mount Policy::Engine => '/', as: :policy_engine
  mount XlaScore::Engine => '/', as: :xla_score_engine
  mount DynamicUi::Engine => '/', as: :dynamic_ui_engine

  # custom_engines ends here

end
