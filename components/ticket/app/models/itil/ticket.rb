class Itil::Ticket < ApplicationRecord

  include Itil::ModelMethods
  include Itil::SaveModelChanges
  include Va::Observer::TicketObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include Itil::ApprovalActions
  include ProjectMethods
  include Itil::ApprovalModelMethods
  include Enrichment::Constant
  include ::SearchConcerns::Esv2CentralSync
  include ::UtilityConcerns::CentralService
  include Freshrelease::FreshreleaseUtil
  self.table_name = "itil_tickets"
  self.primary_key = :id
  
  # approval_status is modified by "status_approval" object
  attr_accessor :status_approval, :project, :skip_workflow_execution

  belongs_to_account
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: 'ticket_id'
  belongs_to :archive_ticket, class_name: 'Helpdesk::ArchivedDB::Ticket', primary_key: 'ticket_id', foreign_key: 'ticket_id', inverse_of: :itil_ticket
  belongs_to :problem, class_name: 'Itil::Problem', foreign_key: 'problem_id'
  belongs_to :change, class_name: 'Itil::Change', foreign_key: 'change_id'
  belongs_to :change_cause, class_name: 'Itil::Change', foreign_key: 'change_cause_id'

  #can the following assoc be removed?
  has_many :cmdb_requests, -> { where(requestable_type: "Itil::Ticket") }, class_name: "Cmdb::Request", 
    foreign_key: "requestable_id", as: :requestable, dependent: :destroy

  has_many :config_items, class_name: "Cmdb::ConfigItem", through: :cmdb_requests, source: :item

  delegate :update_es_index, to: :ticket, allow_nil: true
  delegate :spam?, to: :ticket

  #scope :latest, :order => "updated_at DESC"

  scope :available_problems, -> { where(problem_id: nil).order("updated_at DESC") }

  belongs_to :requested_for_user, class_name: "User", foreign_key: :requested_for
  # before_update :change_approval_status, if: :approval_type_changed?
  after_commit :filter_observer_events, on: :update, if: :is_approval_status_changed?
  after_commit -> { update_approvals_statuses(ticket.latest_approvals) }, if: -> { !destroyed? && !Account.current.approvals_writes_to_service? }
  after_commit :enqueue_workflow_job, on: :update, if: :can_enqueue_job?
  after_commit :publish_report_updates, on: [:update, :create]
  after_commit :publish_ticket_update, :publish_auto_refresh_updates, on: :update
  after_update :project_activity, if: :saved_change_to_project_id?
  after_commit :process_approval, on: :update
  after_commit :enqueue_survey_matching_process, on: :update

  central_publishable central_target: :ticket, blueprint: ::Ticket::TicketBlueprint, on: [:update, :destroy, :create]

  def approval_status
    return Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested] if self[:approval_status].nil? && ( archived ? archive_ticket : ticket ).service_request?
    super
  end

  def ticket_obj=(obj)
    @ticket_obj = obj
  end

  def ticket
    return Helpdesk::Archived::Ticket.load_archived_associations(archive_ticket.display_id, archive_ticket) if archived && !destroyed?
    return @ticket_obj if @ticket_obj.present?
    super
  end

  include ::Itil::Activities
  include ::SearchConcerns::EsIndex
   def publish_report_updates
      begin
        Thread.current[:event_uuid] = self.event_uuid
        [:change_id, :change_cause_id].each do |change_key|
          assoc_change_id, report_key, obj = change_key.eql?(:change_id) ? [change_id, :associated_incidents_initiating_count, change] : [change_cause_id, :associated_incidents_caused_due_to_count, change_cause]
          if model_changes.key?(change_key) || ((!assoc_change_id.nil? && ticket.deleted))
            obj ||= account.itil_changes.find_by(id: model_changes[change_key][0])
            obj.publish_to_rabbitmq('change', 'update', { report_key => [0, 1], :skip_comparison => true } ) unless obj.nil?
          end
        end
        if model_changes.key?(:problem_id)
          model_changes[:problem_id].each do |problem_id|
            if problem_id.present?
              obj = account.problems.find_by(id: problem_id)
              obj.publish_to_rabbitmq("problem","update",{:associated_ticket_count=>[0,1], :skip_comparison => true}) unless obj.nil?
            end
          end
        end
      rescue Exception => e
         HelpdeskReports::Logger.log("Tickets count Publish Error - Report",e)
      end
  end

  def publish_ticket_update
    return if self.ticket.blank?
    begin
      #@REV: need to check cg_enabled before manual publish
      #@REV: for normal publish, valid model changes to be included. ie only if [:approval_status,:requested_for] are changes, publish
      self.ticket.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true, :skip_comparison => true})
    rescue => e
      HelpdeskReports::Logger.log("Ticket Reports - approval_status update manual_publish err", e)
    end
  end

  def publish_auto_refresh_updates
    return if self.ticket.blank?
    begin
      model_chn = (model_changes || {}).keys
      assoc_update = (model_chn & [:problem_id, :change_id, :change_cause_id, :project_id]).any?
      approval_update = (model_chn & [:approval_status, :approval_type]).any?
      self.ticket.manual_ar_publish("update".freeze, {:manual_publish => true, :assoc_update => assoc_update, :approval_update => approval_update})
    rescue => e
      Rails.logger.info("Itil Ticket updation AutoRefresh Publish error")
    end  
  end

  def major_ticket?
    self.hierarchy == 2
  end

  def minor_ticket?
    hierarchy == 1 && !major_ticket_ws_archived?
  end

  def orphan_ticket?
    hierarchy == 0 || (hierarchy == 1 && major_ticket_ws_archived?)
  end

  def major_ticket_ws_archived?
    mjr_tkt = ticket.major_ticket || ticket.major_archived_ticket
    return false if mjr_tkt.nil?
    mjr_tkt.workspace.archived?
  end

  def to_liquid
    @itil_ticket_drop ||= Itil::TicketDrop.new self
  end

  def ticket_changes
    model_changes
  end

  def current_user_id
     user_current = User.current
     user_id = (user_current && user_current.id) || self.status_approval.member_id
  end

  def link_project(project_id)
    self.project_id = project_id
    self.save
  end

  def unlink_project
    self.project_id = nil
    self.save
  end

  def linked_to_change_or_problem?
    model_changes.key?(:change_id) || model_changes.key?(:change_cause_id) || model_changes.key?(:problem_id)
  end

  def activity_data_hash
    @data_hash ||= begin
      data_hash_value = generate_activity_hash
      data_hash_value[:change_id].merge!({ log_for: change || account.itil_changes.find_by(id: model_changes[:change_id][0])}) if model_changes.key?(:change_id)
      data_hash_value[:change_cause_id].merge!({ log_for: change_cause || account.itil_changes.find_by(id: model_changes[:change_cause_id][0])}) if model_changes.key?(:change_cause_id)
      data_hash_value[:problem_id].merge!({ log_for: problem || account.problems.find_by(id: model_changes[:problem_id][0])}) if model_changes.key?(:problem_id)

      data_hash_value.each do |key,value|
        if value[:log_for]
          comment_type = key.eql?(:change_id) ? 'ticket' : 'incident'
          value[:activity_data].merge!(itil_comment_path_hash(value[:log_for].class.name, value[:log_for].display_id, comment_type, ticket.display_id))
          value[:self_log_hash][:activity_data].merge!(itil_comment_path_hash('ticket', ticket.display_id, value[:log_for].class.name, value[:log_for].display_id)) if value.key?(:self_log_hash)
        end
      end

      data_hash_value
    end
  end

  def collect_model_changes
    begin
      @model_changes[:approval_status].map! { |x| x || Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested] } if @model_changes&.dig(:approval_status)&.include?(nil)
      super()
      @central_changes[:attached_association] = []
      @central_changes[:detached_association] = []
      [:change_cause_id, :change_id].each do |key|
        if @central_changes.key?(key)
          type = @central_changes[key].last.nil? ? :detached : :attached
          change = key.eql?(:change_id) ? self.change : change_cause
          change ||= account.itil_changes.find_by(id: @central_changes[key].first)
          @central_changes[type] = central_association_hash(change, true, key.eql?(:change_cause_id))
          @central_changes["#{type.to_s}_association".to_sym] << central_association_hash(change, false, key.eql?(:change_cause_id))
          if type.eql?(:attached) && @central_changes[key].first
            detached_change = account.itil_changes.find_by(id: @central_changes[key].first)
            @central_changes[:detached_association] << central_association_hash(detached_change, false, key.eql?(:change_cause_id))
          end
        end
      end

      if @central_changes.has_key?(:problem_id)
        type = @central_changes[:problem_id].last.nil? ? :detached : :attached
        problem = self.problem.nil? ? account.problems.find_by(id: @central_changes[:problem_id].first) : self.problem
        problem_id = self.problem_id.nil? ? @central_changes[:problem_id].first : self.problem_id
        @central_changes[type] = central_association_hash(problem, true)
        @central_changes["#{type.to_s}_association".to_sym] << central_association_hash(problem)
        if type.eql?(:attached) && @central_changes[:problem_id].first
          detached_problem = account.problems.find_by(id: @central_changes[:problem_id].first)
          @central_changes[:detached_association] << central_association_hash(detached_problem)
        end
      end

    if @central_changes.key?(:project_id)
      type = @central_changes[:project_id].last.nil? ? :detached : :attached
      @central_changes[type.to_sym] = {
        type: :projects,
        id: @central_changes.dig(:project_properties, :display_id),
        name: @central_changes.dig(:project_properties, :title)
      }
      @central_changes["#{type.to_s}_association".to_sym] << @central_changes[type]
    end

    if @central_changes.key?(:freshrelease_properties)
      action = @central_changes[:freshrelease_properties][:action].to_sym
      @central_changes[action] = {
        type: :freshrelease,
        key: @central_changes[:freshrelease_properties][:key],
        name: @central_changes[:freshrelease_properties][:name],
        fr_item_type: @central_changes[:freshrelease_properties][:fr_item_type],
        url: @central_changes[:freshrelease_properties][:url]
      }
      @central_changes["#{action.to_s}_association".to_sym] << @central_changes[action]
    end
    @central_changes.delete(:attached_association) if @central_changes[:attached_association].empty?
    @central_changes.delete(:detached_association) if @central_changes[:detached_association].empty?
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end
  end

  def problem
    Rails.logger.info('ticket-problem association triggered')
    super
  end

  def change
    Rails.logger.info('ticket-change association triggered')
    super
  end

  def change_cause
    Rails.logger.info('ticket-change_cause association triggered')
    super
  end

  private

    def generate_activity_hash
    {
    :change_id => {:owner => User.current, :description => (
      change_id ? 'itil.activities.incident.initiate.linked_to_change.long' : 'itil.activities.incident.initiate.detached_from_change.long'),
      :short_desc => (change_id ? 'itil.activities.incident.initiate.linked_to_change.short' : 'itil.activities.incident.initiate.detached_from_change.short'),
      :activity_data => {}, 
        :self_log_hash => {
          :short_desc => (change_id ? 'itil.activities.change.linked_to_incident.short' : 'itil.activities.change.detached_from_incident.short'),
          :activity_data => {},
          :log_for => ticket
          }},
    :change_cause_id => {:owner => User.current, :description => (
      change_cause_id ? 'itil.activities.incident.caused_by.linked_to_change.long' : 'itil.activities.incident.caused_by.detached_from_change.long'),
      :short_desc => (change_cause_id ? 'itil.activities.incident.caused_by.linked_to_change.short' : 'itil.activities.incident.caused_by.detached_from_change.short'),
      :activity_data => {}, 
        :self_log_hash => {
          :short_desc => (change_cause_id ? 'itil.activities.change.linked_to_incident.short' : 'itil.activities.change.detached_from_incident.short'),
          :activity_data => {},
          :log_for => ticket
          }},
    :problem_id => {:owner => User.current, :description => (
      problem_id ? 'itil.activities.incident.linked_to_problem.long' : 'itil.activities.incident.detached_from_problem.long'),
      :short_desc => (problem_id ? 'itil.activities.incident.linked_to_problem.short' : 'itil.activities.incident.detached_from_problem.short'),
      :activity_data => {}, 
        :self_log_hash => {
          :short_desc => (problem_id ? 'itil.activities.problem.linked_to_incident.short' : 'itil.activities.problem.detached_from_incident.short'),
          :activity_data => {},
          :log_for => ticket
          }}
    }
    end

    def central_v2_operation
      :update
    end

    def process_approval
      return unless can_send_approval_notification?
      notification_type = EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED
      Itil::Notifier.send_with_sidekiq(:notify_approval_process, notification_type, ticket, status_approval)
      Itil::Notifier.send_with_sidekiq(:notify_approval_to_requester, notification_type, ticket, status_approval)

      Helpdesk::TicketNotifier.send_with_sidekiq(:notify_sharers, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC, ticket, status_approval, user_object.try(:id))
    end

    def approval_rejected_or_approved?
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] == self.approval_status || Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] == self.approval_status
    end

    def can_send_approval_notification?
      # should not send notification for approved/rejected when ticket status is resolved or type is changed
      model_changes.include?(:approval_status) && !ticket.deleted? && ticket.active? && ticket.service_request? && Itil::Approval.is_rejected_or_approved.include?(approval_status)
    end

    def can_enqueue_job?
      skip_wf_exe = !skip_workflow_execution?
      can_enqueue = is_approval_status_changed? && (user_present?(WORKFLOW) || approval_rejected_or_approved?) && skip_wf_exe
      Rails.logger.info("can_enqueue_job?: #{can_enqueue}, skip_workflow_execution: #{skip_wf_exe}")
      can_enqueue
    end

    def central_association_hash(obj, load_id = false, change_cause = false)
      mapping_type = "#{self.class.name.demodulize.underscore}_#{obj.class.name.demodulize.underscore}"
      mapping_type << "_cause" if change_cause
      assoc_hash = { type: obj.class.to_s, name: obj.subject, mapping_type: mapping_type }
      load_id ? assoc_hash.merge!(id: obj.id, display_id: obj.display_id) : assoc_hash.merge!(id: obj.display_id)
    end

    # def change_approval_status
    #   active_approvals = self.ticket.approvals.active_approvals
    #   update_approvable_status(active_approvals) if !active_approvals.blank?
    # end
    def push_to_central_v2
      #for pushing to ticket 
      #Avoiding destroy event since it is handled in Helpdesk::Ticket
      unless destroyed?
        params = ticket&.collect_properties_v2
        if transaction_include_any_action?([:create])
          # Remvoing additional keys that are added to model changes when create operation included.
          @central_changes.except!(:account_id, :requested_for, :ticket_id, :created_at, :id)
          params[:central_changes][:model_changes] = @central_changes
          super(params) if ( @central_changes.keys & [:attached_association, :detached_association] ).any?
        else
          params[:central_changes][:model_changes] = @central_changes
          super(params)
        end
      end
      #handling both cases separately for API case where change_id and change_cause_id could be present at the same time.
      [:change_cause_id, :change_id].each do |key|
        if model_changes[key]
          associated_change, ticket_type = key.eql?(:change_cause_id) ? [change_cause, 'change_caused_incident'] : [change, 'associated_ticket']
          associated_change ||= Account.current.itil_changes.find_by(id: model_changes[key][0])
          action = model_changes[key].last.nil? ? 'detached' : 'attached'
          generate_event_id
          super(construct_associated_tkt_changes action, associated_change, ticket_type)
          if action.eql?('attached') && model_changes[key][0]
            detached_change = Account.current.itil_changes.find_by(id: model_changes[key][0])
            generate_event_id
            super(construct_associated_tkt_changes 'detached', detached_change, ticket_type)
          end
        end
      end
      if model_changes[:problem_id]
        action = model_changes[:problem_id].last.nil? ? 'detached' : 'attached'
        associated_problem = problem || Itil::Problem.find_by(id: model_changes[:problem_id][0])
        generate_event_id
        super(construct_associated_tkt_changes action, associated_problem, 'associated_ticket')
      end
      if destroyed?
        super(construct_associated_tkt_changes 'detached', change, 'associated_ticket') if change
        generate_event_id
        super(construct_associated_tkt_changes 'detached', change_cause, 'change_caused_incident') if change_cause
      end
    end

    def construct_associated_tkt_changes action, associated_change, tkt_type
      mapping_type = "#{self.class.name.demodulize.underscore}_#{associated_change.class.name.demodulize.underscore}"
      mapping_type << "_cause" if tkt_type.eql?('change_caused_incident')
      params = associated_change.collect_properties_v2
      params[:central_changes][:model_changes] = { action => { type: tkt_type, display_id: ticket.display_id, subject: ticket.subject, id: ticket.id, mapping_type: mapping_type } }
      params
    end

    def es_force_count_write?
      (@model_changes.keys & itil_ticket_count_es_columns).any?
    end

    def itil_ticket_count_es_columns
      [:approval_status, :requested_for, :hierarchy]
    end

    def enqueue_survey_matching_process
      SidekiqWorker.enqueue(Csat::SurveyMatchWorker, { current_user_id: user_object.try(:id), entity_id: ticket.id , workspace_id: ticket.workspace_id, account_id: account_id, changes: saved_changes.slice('approval_status') }) if account.csat_survey_serv? && saved_changes['approval_status'] && EmailNotification.enabled?(Account.current)
    end

    def user_object
      User.current || Account.current.system_user_from_cache
    end

  # When approval status is changed, workflow job will be enqueued to execute workflow, configured with Approval status event.
  # If current active chains approval sets are waiting for approval event, then workflows should not be enqueued. Instead, the
  # workflow waiting for Approval event should resume
  def skip_workflow_execution?
    skip_workflow_execution.nil? ? false : skip_workflow_execution
  end
end
