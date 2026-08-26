class Helpdesk::Ticket
  module ItilAssociations
  extend ActiveSupport::Concern

  included do
 #  belongs_to :change , :class_name => 'Itil::Change'
    has_one :onboarding_request
    has_one :offboarding_request, class_name: 'Offboarding::OffboardingRequest'
    has_one :itil_ticket, class_name: 'Itil::Ticket', dependent: :destroy
    accepts_nested_attributes_for :itil_ticket, update_only: true

    has_one :problem, through: :itil_ticket
    has_many :itil_tasks, as: :taskable, class_name: 'Itil::ItTask', dependent: :destroy
    has_many :all_itil_tasks, -> { unscope(where: :deleted) }, as: :taskable, class_name: 'Itil::ItTask'

    has_many :time_sheets, -> { includes(user: :avatar).order(:executed_at) }, 
       class_name: 'Helpdesk::TimeSheet', as: 'workable', dependent: :destroy

    has_many :cmdb_requests, -> { where(requestable_type: "Helpdesk::Ticket") }, class_name: "Cmdb::Request", 
      foreign_key: "requestable_id", as: :requestable, dependent: :destroy

    has_many :application_requests, -> { where(requestable_type: 'Helpdesk::Ticket') }, class_name: 'Cmdb::ApplicationRequest',
      foreign_key: 'requestable_id', as: :requestable, dependent: :destroy

    has_one :onboarding_data, -> { where(requestable_type: "Helpdesk::Ticket") }, class_name: "OnboardingData", 
      foreign_key: "requestable_id", as: :requestable, dependent: :destroy

    has_one :offboarding_data, -> { where(requestable_type: "Helpdesk::Ticket") }, class_name: "Offboarding::OffboardingData",
           foreign_key: "requestable_id", as: :requestable, dependent: :destroy

    has_many :config_items, -> { where(deleted: false, disabled: false) }, class_name: "Cmdb::ConfigItem", 
      through: :cmdb_requests, source: :item

    has_many :cmdb_impacted_services, -> { impacted_service_requests }, class_name: 'Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy
    has_many :cmdb_impacted_assets, -> { impacted_assets }, class_name: 'Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy
    has_many :config_service_items, -> { active_services }, class_name: "Cmdb::ConfigItem", through: :cmdb_impacted_services, source: :item

    has_many :applications, -> { where(deleted: false) }, class_name: 'Cmdb::Application',
      through: :application_requests, source: :item

    has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy, inverse_of: :helpdesk_tickets
    has_many :requested_approvals, -> { where(["approval_status = ?", ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]]) }, 
      as: :approvable, class_name: 'Itil::Approval', dependent: :destroy

    has_many :requested_catalog_items, class_name: "Catalog::RequestedItem", foreign_key: :service_request_id , 
      dependent: :destroy,autosave: true
    has_many :catalog_items, -> { where(deleted: false) }, class_name: "Catalog::Item", through: :requested_catalog_items, 
      source: :item
    has_many :loaned_assets, class_name: "Cmdb::ConfigItem", through: :requested_catalog_items, 
      source: :config_items
    has_many :requested_item_attachments, through: :requested_catalog_items, source: :default_attachments
    has_many :requested_item_cloud_files, through: :requested_catalog_items, source: :cloud_files

    has_many :minor_tickets_association, class_name: "Helpdesk::MajorMinorTicket", foreign_key: :major_ticket_id, 
      dependent: :destroy
    has_many :minor_tickets, through: :minor_tickets_association

    has_many :minor_archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :minor_tickets_association, foreign_key: "minor_ticket_id"

    has_one :major_tickets_association, class_name: "Helpdesk::MajorMinorTicket", foreign_key: :minor_ticket_id,
      dependent: :destroy
    has_one  :major_ticket, through: :major_tickets_association

    has_one :major_archived_ticket, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :major_tickets_association, foreign_key: "major_ticket_id"

    has_many :yammer_feed, class_name: "Integrations::YammerFeed", as: 'local_integratable'

    has_many :integrated_resources, class_name: 'Integrations::IntegratedResource',as: 'local_integratable', 
      dependent: :destroy

    has_one :phone_call, -> { where(installed_application_id: ::Account.current.freshcaller_account.try(:id)) }, class_name: 'Integrations::IntegratedResource',as: 'local_integratable'

   has_many :predecessor_tickets_mappings, class_name: 'TicketMappings', foreign_key: 'predecessor_ticket_id', dependent: :destroy, inverse_of: :predecessor_ticket
   has_many :successor_tickets_mappings, class_name: 'TicketMappings', foreign_key: 'successor_ticket_id', dependent: :destroy, inverse_of: :successor_ticket
   has_many :successor_ticket, through: :predecessor_tickets_mappings
   has_many :successor_archived_tickets, through: :predecessor_tickets_mappings
    #should be used only if freshcaller_account.present? 

   has_many :changes_mapping, -> { where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:change]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: 'primary_item_id', dependent: :destroy
   has_many :itil_changes, class_name: 'Itil::Change', through: :changes_mapping, source: :secondary_requestable, source_type: 'Itil::Change'

   has_many :change_causes_mapping, -> { where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:change_cause]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: 'primary_item_id', dependent: :destroy
   has_many :itil_change_causes, class_name: 'Itil::Change', through: :change_causes_mapping, source: :secondary_requestable, source_type: 'Itil::ChangeCause'

   has_many :problems_mapping, -> { where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: 'primary_item_id', dependent: :destroy
   has_many :itil_problems, class_name: 'Itil::Problem', through: :problems_mapping, source: :secondary_requestable, source_type: 'Itil::Problem'

   # Add JourneyRequest association
   has_many :journey_requests_mapping, -> { where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:journey_request]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: 'primary_item_id', dependent: :destroy
   has_many :itil_journey_requests, class_name: 'Journey', through: :journey_requests_mapping, source: :secondary_requestable, source_type: 'Journey'

   has_one :task_dependency, -> { where(taskable_type: 'Helpdesk::Ticket') }, class_name: 'Itil::ItTaskDependency',
      foreign_key: 'taskable_id', as: :taskable, dependent: :destroy
   delegate :tasks_dependency_type, to: :task_dependency, allow_nil: true
  end

 def itil_module_mappings
   account.itil_module_mappings.where("itil_module_mappings.primary_item_id = #{id} and primary_item_type='#{self.class.name}'")
 end
  end
end
