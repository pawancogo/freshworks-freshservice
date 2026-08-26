# frozen_string_literal: true

class Helpdesk::Ticket
  module Associations
      extend ActiveSupport::Concern

  included do
  include ::Ticket::TicketCommonAssociations
  belongs_to_account

  has_flexiblefields class_name: 'Flexifield', foreign_key: 'flexifield_set_id', inverse_of: 'flexifield_set'

  has_one :flexifield_data, -> { select((::Current.ff_columns || ::Account.current.flexifields_names_from_cache.values).push(:id, :flexifield_set_id)) }, class_name: 'Flexifield', foreign_key: 'flexifield_set_id', inverse_of: 'flexifield_set'

  has_many_attachments

  has_many :inline_attachments, -> { where(attachable_type: "Ticket::Inline") }, class_name: "Helpdesk::Attachment", 
    foreign_key: "attachable_id", dependent: :destroy

  has_many_cloud_files

  has_many :ticket_responders, class_name: 'Helpdesk::TicketResponder', dependent: :delete_all, inverse_of: :ticket
  accepts_nested_attributes_for :ticket_responders

  has_one :ticket_body, -> { ::Helpdesk::TicketBody.default_select }, 
    class_name: 'Helpdesk::TicketBody', dependent: :destroy, inverse_of: :ticket

  accepts_nested_attributes_for :ticket_body, update_only: true

  has_one :resolution_notes, -> { ::Helpdesk::ResolutionNotes.default_select },
  class_name: 'Helpdesk::ResolutionNotes', dependent: :destroy, inverse_of: :ticket

  delegate :resolution_notes_data, to: :resolution_notes, allow_nil: true

  accepts_nested_attributes_for :resolution_notes, update_only: true

  has_one :unscoped_ticket_body, class_name: 'Helpdesk::TicketBody', inverse_of: :ticket

  belongs_to :email_config

  has_many :notes, class_name: 'Helpdesk::Note', as: 'notable', dependent: :destroy# TODO-RAILS3 Need to cross check, foreign_key: :id

  has_many :outgoing_email_failures, class_name: 'OutgoingEmailFailure', as: 'failable', dependent: :delete_all

  has_many :public_notes, -> { where(private:  false, deleted: false) },
    class_name: 'Helpdesk::Note', as: 'notable'
    
  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :destroy

  has_many :reminders, class_name: 'Helpdesk::Reminder', dependent: :destroy

  has_many :subscriptions, -> { where(share_type: ::Helpdesk::Subscription::TICKET_SHARED_TYPES[:watcher]) },  class_name: 'Helpdesk::Subscription', dependent: :destroy

  has_many :tag_uses, as: :taggable, class_name: 'Helpdesk::TagUse', dependent: :destroy
  accepts_nested_attributes_for :tag_uses, update_only: true

  has_many :tags, class_name: 'Helpdesk::Tag', through: :tag_uses

  has_one :ticket_states, class_name:'Helpdesk::TicketState', dependent: :destroy, inverse_of: :tickets
  accepts_nested_attributes_for :ticket_states

  delegate :closed_at, :resolved_at, :first_response_time, :assigned_at, :acknowledged_at, :inbound_count, :first_resp_time_by_bhrs, :avg_response_time_by_bhrs, :avg_agent_response_time_by_bhrs, :avg_response_time, :resolution_time_by_bhrs, :first_call_resolution?,
    to: :ticket_states, allow_nil: true
  
  delegate :active?, :open?, :is_closed, :closed?, :resolved?, :pending?, :onhold?, :onhold_and_closed?, 
    to: :ticket_status, allow_nil: true

  has_many :survey_handles, as: :surveyable, dependent: :destroy
  has_many :survey_results, as: :surveyable
  has_many :support_scores, as: :scorable, dependent: :destroy
  
  has_many :time_sheets, -> { order(:executed_at) }, class_name: 'Helpdesk::TimeSheet', as: 'workable', 
    dependent: :destroy

  has_many :running_time_sheets, -> { where(timer_running: true).order(:executed_at) },
    class_name: 'Helpdesk::TimeSheet', as: 'workable', dependent: :destroy

  has_many :all_time_sheets, class_name: 'Helpdesk::TimeSheet', as: 'workable', inverse_of: :workable

  has_many :purchase_order_association, -> { where(module_id: ::Pom::PurchaseOrderAssociation::MODULE_TYPES[:ticket]) }, class_name: "Pom::PurchaseOrderAssociation", foreign_key: :item_id, dependent: :destroy
  has_many :purchase_orders, class_name: 'Pom::PurchaseOrder', through: :purchase_order_association

  has_one :article_ticket, dependent: :destroy
  has_one :article, through: :article_ticket

  has_one :ticket_additional_data, class_name: "Helpdesk::TicketAdditionalData", dependent: :destroy
  has_one :multi_select_values, class_name: "Helpdesk::TicketMsValue", inverse_of: :ticket, dependent: :destroy
  has_one :non_filterable_data, class_name: 'Helpdesk::TicketTextFieldData', dependent: :destroy
  accepts_nested_attributes_for :ticket_additional_data
                            
  has_one :schema_less_ticket, -> {
    ::Helpdesk::SchemaLessTicket.default_select
  }, class_name: 'Helpdesk::SchemaLessTicket', dependent: :destroy, inverse_of: :ticket

  has_one :unscoped_schema_less_ticket, class_name: 'Helpdesk::SchemaLessTicket', inverse_of: :ticket

  has_many :sharer_subscriptions, -> { where(share_type: ::Helpdesk::Subscription::TICKET_SHARED_TYPES[:sharer]) }, class_name: 'Helpdesk::Subscription', dependent: :destroy
  has_many :shared_users, -> { users }, through: :sharer_subscriptions, class_name: 'User', source: :user

  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

  has_many :collabs, class_name: 'Itil::Collab', as: :context, dependent: :destroy, inverse_of: :context

  has_one :meeting, class_name: 'Itil::CollabMeeting', as: :context, dependent: :destroy, inverse_of: :context

  has_many :servicebot_threads, as: :threadable, class_name: 'ServicebotThread', dependent: :destroy, inverse_of: :threadable

  def schema_less_ticket
    super || build_schema_less_ticket
  end

  def build_non_filterable_data
    super
    ::Helpdesk::TicketTextFieldData::JSON_COLUMNS.each do |column_name|
      non_filterable_data.send("#{column_name}=", {})
    end
  end

  def workspace
    ::Workspace.current_workspace(read_attribute(:workspace_id))
  end

  [
    :product_id, :to_emails, :header_info, :st_survey_rating, :survey_rating_updated_at, 
    :access_token, :escalation_level, :sla_policy_id, :sla_policy, :sender_email, 
    :parent_ticket, :reports_hash, :ml_tfs_attributes, :sds_spam_score,
    :knowledge_cue_info, :status_page_ref_id, :planned_start_date, :planned_end_date,
    :planned_effort, :created_by_details, :response_suggestion_info,
    :summary_info, :summary, :promoted_at, :conv_store_id, :survey_trigger_info, :alerts_info, :skill_id, :assignment_policy_id, :detected_languages_change, :reply_translation_disabled_user_ids,
    :source_portal_id
  ].each do |field|
    delegate field, :"#{field}=", to: :schema_less_ticket
  end

  [
    :acknowledged_by, :acknowledged_by_id
  ].each do |field|
    delegate field, to: :schema_less_ticket
  end

  delegate :acknowledged_by_id_changed?, :acknowledged_by_id_previously_changed?, :acknowledged_by_id_was, :status_page_ref_id_changed?, :status_page_ref_id_was, :summary_changed?, :promoted_at_was, :promoted_at_changed?, to: :schema_less_ticket

  [ :skip_notification, :trashed, :manual_dueby ].each do |field|
    delegate field, :"#{field}=", :"#{field}?", to: :schema_less_ticket
  end
  delegate :parent, :planned, :planned_effort_in_minutes, to: :schema_less_ticket

  has_many :communications, class_name: 'Communication::CommunicationMessage', primary_key: :display_id, foreign_key: :object_id, inverse_of: :ticket
  has_one :post_incident_report, dependent: :destroy, inverse_of: :ticket

  has_many :status_page_module_mappings, as: :module, dependent: :delete_all, class_name: 'StatusPage::ModuleMapping', inverse_of: :module
  alias_method :status_page_incidents, :status_page_module_mappings
  end
  end
end
