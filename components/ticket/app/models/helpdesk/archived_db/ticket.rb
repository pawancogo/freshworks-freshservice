# frozen_string_literal: true
# this is DB model and stores the mapping entry information of Lego
class Helpdesk::ArchivedDB::Ticket < ApplicationRecord

  include ::Ticket::TicketCommonAssociations
  include Itil::ApprovalHelperMethods
  include Itil::ApprovalModelHelper
  include Workspace::NonArchivedScope
  include Portal::WorkspaceScope
  include Mobile::Actions::Ticket
  include Search::ElasticSearchIndex
  include ::UtilityConcerns::CentralService

  HELPDESK_TICKET_ATTRIBUTES = %w(email_config_id to_email cc_email import_id spam deleted)

  self.primary_key = :ticket_id
  self.table_name =  :ticket_archived_data

  scope :request_type_tickets, lambda {
    where(ticket_type: TicketConstants::SR_TYPES_BY_NAME.keys)
  }

  ASSOCIATION_TYPE = "Helpdesk::ArchivedDB::Ticket".freeze

  has_many :notes, -> { where(notable_type:  ASSOCIATION_TYPE) } , class_name: 'Helpdesk::Note', foreign_key: 'notable_id'
  has_many :attachments, -> { where(attachable_type:  ASSOCIATION_TYPE) } , class_name: 'Helpdesk::Attachment', foreign_key: 'attachable_id'
  has_many :time_sheets, -> { where(workable_type:  ASSOCIATION_TYPE); order(:executed_at) }, class_name: 'Helpdesk::TimeSheet', foreign_key: 'workable_id'
  has_many :itil_tasks, -> { where(taskable_type:  ASSOCIATION_TYPE) }, class_name: 'Itil::ItTask', foreign_key: 'taskable_id'
  has_many :approvals, -> { where(approvable_type:  ASSOCIATION_TYPE) }, class_name: 'Itil::Approval', foreign_key: 'approvable_id'

  has_one :itil_ticket, class_name: 'Itil::Ticket', foreign_key: :ticket_id, inverse_of: :archive_ticket
  has_many :requested_catalog_items, class_name: "Catalog::RequestedItem", foreign_key: :service_request_id
  has_many :tag_uses, -> { where(taggable_type:  'Helpdesk::Archived::Ticket') } ,class_name: 'Helpdesk::TagUse', foreign_key: 'taggable_id'
  has_many :tags, class_name: 'Helpdesk::Tag', through: :tag_uses

  attr_accessor :highlight_subject
  attr_reader :archived_ticket

  belongs_to_account
  belongs_to :user, class_name: 'User', inverse_of: :archived_tickets
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :email_config

  serialize :meta_data

  alias_attribute :department_id, :department_id_value

  delegate :approval_status, to: :itil_ticket, allow_nil: true

  scope :scope_for_privilege, lambda { |user, privilege| where(agent_scope_permission(user, privilege)) if user.agent? }

  # currently used for handling the major-minor archived tickets
  def collect_properties_v2
    archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(display_id)
    archived_ticket&.collect_properties_v2&.merge!(
      payload_type: 'ticket_update'
    ) || {}
  end

  class << self # Class Methods
    def permissible(user, workspace_id = nil)
      return where(requester_id: user.id) if user.customer?
      permissible_query = Helpdesk::Ticket.permissible_query(user, workspace_id)
      return where([]) if permissible_query.blank?
      permissible_query = [permissible_query.gsub('helpdesk_tickets', table_name)]
      where(permissible_query)
    end

    def as_blueprint(options = {})
      ::Ticket::TicketBlueprint.render_as_json(where(nil), options)
    end

    def agent_scope_permission(user, privilege = :manage_tickets)
      permission = user.agent.find_scope('ticket', false, privilege)
      permissible_ids(user, permission, privilege)
    end

    def permissible_ids(user, permission, privilege = :manage_tickets)
      case permission
      when :all_tickets, :all
        #  Need to add restricted workspace conditions here for ESM accounts
        if Account.current.secret_groups_enabled?
          unaccessible_group_ids = user.unaccessible_group_ids_to_user
          return [] if unaccessible_group_ids.blank?
          ['ticket_archived_data.group_id is NULL OR ticket_archived_data.group_id not in (?)', unaccessible_group_ids]
        else
          []
        end
      when :group_tickets, :group, :spec_group
        ['ticket_archived_data.group_id in (?) OR ( ticket_archived_data.group_id is NULL and ticket_archived_data.responder_id = ?)',
          user.privileged_groups(privilege).insert(0, 0), user.id]
      when :assigned_tickets, :assigned
        ['ticket_archived_data.responder_id =? and (ticket_archived_data.group_id is NULL or ticket_archived_data.group_id in (?))', user.id, user.agent_groups.pluck(:group_id).insert(0, 0)]
      end
    end
  end

  def archive_ticket?
    true
  end

  def sharer_access?(user)
    Helpdesk::Subscription.find_by(ticket_id: ticket_id, user_id: user.id)
  end

  def to_mob_json_index
    archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(display_id, self)
    cloned_mob_json_search = MOB_ESM_JSON_INDEX.clone
    archived_ticket.as_json(cloned_mob_json_search, false)
  end

  def to_mob_json_search
    archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(display_id, self)
    cloned_mob_json_search = MOB_JSON_SEARCH.clone
    cloned_mob_json_search[:only] << :workspace_id
    archived_ticket.as_json(cloned_mob_json_search, false)
  end

  def requester_name
    requester.name || requester_info
  end

  def created_at
    meta_data[:ticket_created_at]
  end

  def closed_at
    self.meta_data[:ticket_closed_at]
  end

  def ticket_subject_style
    self.meta_data[:state]
  end

  def status_details
    self.meta_data[:status_details]
  end

  def human_display_id
    return "#{TicketConstants::TICKET_TYPES_PREFIX_MAPPING[ticket_type]}-#{display_id}" if TicketConstants::TICKET_TYPES_PREFIX_MAPPING.key?(ticket_type)
    display_id
  end

  def service_request?
    TicketConstants.request_ticket_type?(ticket_type)
  end

  # archived tickets will always be in closed status
  def completed?
    true
  end

  def requester_status_name
    Helpdesk::TicketStatus.translate_status_name(ticket_status, 'customer_display_name')
  end

  def as_blueprint(options = {})
    ::Ticket::TicketBlueprint.render_as_json(self, options)
  end

  def requester_status_name
    Helpdesk::TicketStatus.translate_closed_status
  end

  def agent_name(no_agent: I18n.t('admin.skills.index.no_agent_label'))
    responder&.name || no_agent
  end

  def incident?
    ticket_type == INCIDENT
  end

  def parent_es_model?
    true
  end

  def central_v2_operation # for removing es document from search with new worker.
    :destroy
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  HELPDESK_TICKET_ATTRIBUTES.each do |attribute|
    define_method "#{attribute}" do
      attr_value = self.meta_data[attribute.to_sym]
      Helpdesk::Ticket.columns_hash[attribute].type == :boolean && attr_value.nil? ? false : attr_value
    end
  end

  def es_highlight(item)
    send("highlight_#{item}") || h(truncate(send(item.to_s), length: 250))
  end

  def blueprint
    Ticket::TicketBlueprint
  end

  def source_name # override this method as to prevent calling method from bo/lego_util.rb.
    TicketConstants.translate_source_name(source)
  end

  def central_v2_target # sending target as ':ticket' to avoid making changes in hypertrail side just for timesheet update.
    :ticket
  end

  def reply_email_config
    email_config = email_config_id
    (email_config && Account.current.email_configs.where(id: email_config.to_i)) || workspace.primary_email_config
  end

  def to_liquid
    @helpdek_archived_ticket_drop ||= ::Ticket::TicketDrop.new self
  end

  def push_archived_dependencies
    dependent_models = [:notes, :requested_catalog_items]
    dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
    dependent_models.each do |dependent_model|
      safe_send(dependent_model).find_each(batch_size: 100) do |record|
        next if dependent_model == :notes && record.meta?
        record.generate_event_id
        record.remove_es_document
        record.push_archived_central_payload
      end
    end
  end

  def push_ticket_archived_central_payload
    params = collect_properties_v2
    # handle ticket_archived payload
    central_params = params.merge(
      central_properties: (params[:central_properties].merge(archived: false)),
      payload_type: 'ticket_archived',
      central_operation: 'destroy'
    )
    push_to_central_v2(central_params)
  end

  def archived_ticket
    @_archived_ticket ||= Helpdesk::Archived::Ticket.load_archived_associations(display_id)
  end

  # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=SEARCH&title=Adding+method_missing+for+archived+ticket
  def method_missing(method, ...)
    begin
      archived_ticket.respond_to?(method) ? archived_ticket.send(method, ...) : super
    rescue NoMethodError => e
      NewRelic::Agent.notice_error(e, {method_name: method})
    end
  end
end
