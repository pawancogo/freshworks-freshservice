# encoding: utf-8
class Helpdesk::TicketStatus < ApplicationRecord
  
  self.primary_key = :id
  include RedisDisplayId::Enabler
  include ::Ticket::TicketField::TicketStatus
  include Cache::Memcache::Helpdesk::TicketStatus
  include ::UtilityConcerns::CentralService
  include Workspace::ChoiceHelper
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  
  self.table_name =  "helpdesk_ticket_statuses"

  belongs_to_account

  attr_accessor :non_sanitized_name
  validates_length_of :non_sanitized_name, in: 1..50 , if: -> { try(:non_sanitized_name) } # changed from 25 to 50
  validates_presence_of :name, message: I18n.t('status_name_validate_presence_msg')

  belongs_to :ticket_field, class_name: 'Helpdesk::TicketField'

  has_many :tickets, -> (status) { where("helpdesk_tickets.account_id = #{status.account_id}") },
    class_name: 'Helpdesk::Ticket', foreign_key: "status", primary_key: "status_id"

  after_update :update_tickets_sla_on_status_change
  enable_redis_display_id key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:ticket_status_display_id, Account.current.id)}" },
                          column: :status_id
  after_commit :clear_statuses_cache
  central_publishable central_target: :ticket_status, blueprint: ::Ticket::TicketStatusBlueprint
  
  scope :visible, -> { where(deleted: false) }
  scope :ticket_statuses, -> { order(:position) }

  acts_as_list scope: :account_id
  xss_sanitize only: [:customer_display_name], plain_sanitizer: [:customer_display_name]
  alias_attribute :title, :name
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  handle_sandbox_operation parent_module: 'helpdesk/ticket_field', parent_column: :ticket_field_id
  
  def self.display_name
    user = User.current
    user.try(:customer?) ? "customer_display_name" : "name"
  end

  def self.translate_closed_status(disp_col_name = nil)
    st_name = (User.current.try(:customer?) || disp_col_name) ? "This ticket has been Closed" : "Closed"
    I18n.t(st_name.gsub(" ", "_").downcase, default: CustomTranslate.label(st_name))
  end

  def self.translate_status_name(status, disp_col_name=nil)
    st_name = disp_col_name.nil? ? status.send(display_name) : status.send(disp_col_name)
    DEFAULT_STATUSES.key?(status.status_id) ? 
      I18n.t(st_name.gsub(" ","_").downcase, default: CustomTranslate.label(st_name)) : CustomTranslate.label(st_name)
  end

  def self.statuses_list(account)
    account.ticket_status_values_from_cache.map{ |status|
      status_hash = {
        status_id: status.status_id, 
        name: translate_status_name(status, "name"),
        default_name: DEFAULT_STATUSES.key?(status.status_id) ? I18n.t(DEFAULT_STATUSES[status.status_id].downcase) : '',
        customer_display_name: translate_status_name(status, "customer_display_name"), 
        stop_sla_timer: status.stop_sla_timer, 
        deleted: status.deleted,
        choice_enabled: status.choice_ws_enabled
      }
      status_hash
    }
  end
  
  def self.statuses(account)
    disp_col_name = self.display_name
    account.ticket_status_values_from_cache.map{|status| 
      [translate_status_name(status, disp_col_name), status.status_id] 
    }
  end
  
  def self.status_keys_by_name(account)
    CaseInsensitiveHash.new(statuses_from_cache(account).to_h)
  end

  def self.status_names(account)
    disp_col_name = self.display_name
    account.ticket_status_values_from_cache.map{|status| 
      [status.status_id, translate_status_name(status, disp_col_name)]
    }
  end
  
  def self.status_names_by_key(account)
    Hash[status_names_from_cache(account)]
  end

  def self.donot_stop_sla_statuses(account)
    ticket_statuses.visible.where(account_id: account.id, stop_sla_timer: false).pluck(:status_id)
  end
  
  def self.onhold_statuses(account)
    ticket_statuses.visible.where(account_id: account.id, stop_sla_timer: true).where.not(status_id: RESOLVED_STATUSES).pluck(:status_id)
  end
  
  def self.onhold_and_closed_statuses(account)
    ticket_statuses.visible.where(account_id: account.id, stop_sla_timer: true).pluck(:status_id)
  end

  def self.unresolved_statuses(account)
    status_ids = statuses_from_cache(account).map(&:last)
    status_ids.reject{|id| RESOLVED_STATUSES.include?(id)}
  end
  
  def update_tickets_sla_on_status_change
    opt = { ticket_status_id: id }
    if saved_change_to_deleted?
      opt[:deleted_changed] = true
    elsif saved_change_to_stop_sla_timer?
      opt[:stop_sla_timer_changed] = true
    end
    SidekiqWorker.enqueue(Ticket::TicketSlaUpdate, opt)
  end
  
  def active?
    !(RESOLVED_STATUSES.include?(status_id))
  end
  
  def open?
   (status_id == OPEN) #or (Helpdesk::TicketStatus.donot_stop_sla_statuses(account).include?(status_id))
  end
  
  def closed?
   (status_id == CLOSED)
  end
  alias :is_closed :closed?
  
  def resolved?
   (status_id == RESOLVED)
  end
  
  def pending?
   (status_id == PENDING)
  end
 
  def onhold?
   Helpdesk::TicketStatus.onhold_statuses(account).include?(status_id)
  end

  def onhold_and_closed?
   account.onhold_and_closed_statuses_from_cache.include?(status_id)
  end

  def update_tickets_sla
    tickets.includes(:ticket_states).visible.find_each(batch_size: 300) do |fetch_ticket|
      begin
        if stop_sla_timer? or deleted?
          fetch_ticket.ticket_states.sla_timer_stopped_at ||= Time.zone.now
        else
          fetch_ticket.ticket_states.sla_timer_stopped_at = nil
        end
        fetch_ticket.ticket_states.save
        fetch_ticket.trigger_central_changes_v2
      rescue => e
        NewRelic::Agent.notice_error(e, {account_id: account_id, ticket_id: fetch_ticket.id})
      end
    end
  end

  def update_tickets_dueby
    if stop_sla_timer?
      update_tickets_sla
    else
      tickets.visible.joins("INNER JOIN helpdesk_ticket_states on helpdesk_tickets.id = helpdesk_ticket_states.ticket_id
        and helpdesk_tickets.account_id = helpdesk_ticket_states.account_id")
        .where('helpdesk_ticket_states.sla_timer_stopped_at IS NOT NULL').preload(:ticket_states)
        .find_each(batch_size: 300) do |fetch_ticket|
        begin
          ticket_dueby_changes = {}
          if(fetch_ticket.due_by > fetch_ticket.ticket_states.sla_timer_stopped_at)
            old_due_by = fetch_ticket.due_by
            fetch_ticket.update_dueby
            # fetch_ticket.send(:update_without_callbacks)
            fetch_ticket.update_columns(due_by: fetch_ticket.due_by, frDueBy: fetch_ticket.frDueBy)

            ticket_dueby_changes[:due_by] = [old_due_by, fetch_ticket.due_by]
            begin
              fetch_ticket.manual_publish_to_rmq(
                "update",
                RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY,
                {model_changes: { due_by_time:
                [old_due_by, fetch_ticket.due_by] },
                ingest_timestamp: Time.now.to_f})
            rescue => e
              HelpdeskReports::Logger.log("ETL manual publish exception - sla due_by updation", e)
            end
          end
          fetch_ticket.ticket_states.sla_timer_stopped_at = nil
          fetch_ticket.ticket_states.save
          fetch_ticket.trigger_central_changes_v2(ticket_dueby_changes) # central sync for Reports & IRP
        rescue => e
          NewRelic::Agent.notice_error(e, {account_id: account_id, ticket_id: fetch_ticket.id})
        end
      end
    end
  end

  # overriding it here since non-sanitized name length has to be validated.
  # plain_sanitizer is used here. Value is escaped and sent from frontend.
  def name=(value)
    self.non_sanitized_name = CGI.unescapeHTML(value)
    write_attribute(:name, RailsFullSanitizer.sanitize(value))
  end

  def trigger_sb_post_added
    trigger_sb_central_changes
    clear_statuses_cache
  end

  def trigger_sb_post_modified
    trigger_sb_central_changes
    update_tickets_sla_on_status_change
    clear_statuses_cache
  end

  def trigger_sb_post_deleted
    trigger_sb_central_changes
    clear_statuses_cache
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def self.trigger_post_signup_callbacks
    send(:push_fields_to_central)
  end

  class << self
    include Cache::Memcache::Helpdesk::TicketStatus
  end

  #@REV: to be moved to initializer
  include Itil::SaveModelChanges
  include FsRabbitMq::Publisher

  def parse_model_changes(_changes)
    if _changes.has_key?(:ticket_field_id)
      _changes[:field_id] = _changes.delete(:ticket_field_id)
    end
    if _changes.has_key?(:is_default)
      _changes[:default] = _changes.delete(:is_default)
    end
    _changes
  end

  def im_visibility
    false
  end

  def im_parent
    ticket_field
  end
  alias_method :im_dependency_root, :im_parent

  private

  def get_max_display_id(_column)
    (self.class.where(is_default: false).maximum(:status_id) || BEGIN_STATUS_ID) + 1
  end

  def update_association_es?
    Ticket::Search::TicketStatus.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Ticket::Search::TicketStatus.fetch_custom_write_params(self)
  end

  def config_module_type
    'TicketStatusChoiceConfiguration'
  end

  def self.push_fields_to_central
    ticket_statuses.select(&:is_default).each do |field|
      begin
        AccountSignup::FixturesHelper.push_to_central(:ticket_status, field)
      rescue => e
        AccountSignup::FixturesHelper.log_push_error(:ticket_status, field, e)
      end
    end
  end
end
