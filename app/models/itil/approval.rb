class Itil::Approval < ApplicationRecord

  self.table_name = "itil_approvals"
  
  include Mobile::Actions::Itil::Approval
  include Itil::ApprovalActions
  include ::UtilityConcerns::CentralService
  include Itil::ApprovalHelperMethods
  include ServiceBot::Notifications::Approval
  include ServiceBotApprovalMethods
  include SecurityNotification
  include ::ArchivalConcerns::PolymorphicAgreement

  serialize :remark

  belongs_to_account
  belongs_to :approvable, polymorphic: true
  belongs_to :user

  belongs_to :member, class_name: "User"
  belongs_to :delegatee, -> { select("id, name, email, deleted, helpdesk_agent, string_uc02, language") }, class_name: "User", foreign_key: :delegatee_id

  belongs_to :itil_changes, class_name: 'Itil::Change', foreign_key: :approvable_id, inverse_of: :approvals
  belongs_to :helpdesk_tickets, class_name: 'Helpdesk::Ticket', foreign_key: :approvable_id, inverse_of: :approvals

  attr_accessor :email_content, :from, :description, :subject, :default_template
  APPROVALS_STATUSES = [
    [:requested,        :requested ,       0,  '#7ebf00' , 'Requested'],
    [:approved,         :approved,         1,  '#008ff9' , 'Approved'],
    [:rejected,         :rejected,         2,  '#ffb613' , 'Rejected'],
    [:cancelled,        :cancelled,        3,  '#FF6347' , 'Cancelled'],
    [:not_requested,    :not_requested ,   4,  '#6A5ACD' , 'Not Requested'],
    [:peer_responded,   '',                5,  '' , 'Peer Responded']
  ]
  # For Peer responded status no translation or colour code required as its used only for backend purposes

  APPROVAL_OPTIONS = APPROVALS_STATUSES.map { |i| [i[1], i[2]] }
  APPROVAL_NAMES_BY_KEY = Hash[APPROVALS_STATUSES.map { |i| [i[2], i[1]] }]
  APPROVAL_NAMES_BY_TOKEN = Hash[APPROVALS_STATUSES.map { |i| [i[0], i[1]] }]
  APPROVAL_KEYS_BY_TOKEN = Hash[APPROVALS_STATUSES.map { |i| [i[0], i[2]] }]
  # APPROVAL_KEYS_BY_NAME = Hash[*APPROVALS_STATUSES.map { |i| [i[1], i[2]] }.flatten]
  APPROVAL_TOKEN_BY_KEY = Hash[APPROVALS_STATUSES.map { |i| [i[2], i[0]] }]
  APPROVALS_STATUS_COLOR_BY_KEY = Hash[APPROVALS_STATUSES.map { |i| [i[0], i[3]] }]
  APPROVAL_STATUS_NAME_BY_KEY = Hash[APPROVALS_STATUSES.map { |i| [i[2], i[4]] }]

  APPROVAL_TYPES = [
    [:everyone, 'everyone',   1 ],
    [:anyone  , 'anyone'  ,   2 ],
    [:majority, 'majority',   3 ],
    [:first_responder, 'first_responder', 4],
  ] 

  APPROVAL_TYPES_BY_KEY = Hash[APPROVAL_TYPES.map { |i| [i[2], i[0]] }]
  APPROVAL_TYPES_KEYS_BY_TOKEN = Hash[APPROVAL_TYPES.map { |i| [i[0], i[2]] }]
  APPROVAL_TYPE_NAMES_BY_KEY = Hash[APPROVAL_TYPES.map { |i| [i[2], i[1]] }]
  APPROVED_OR_REJECTED_OR_PEER_RESPONDED = [APPROVAL_KEYS_BY_TOKEN[:approved], APPROVAL_KEYS_BY_TOKEN[:rejected], APPROVAL_KEYS_BY_TOKEN[:peer_responded]]
  APPROVED_OR_REJECTED = [APPROVAL_KEYS_BY_TOKEN[:approved], APPROVAL_KEYS_BY_TOKEN[:rejected]]
  APPROVED_OR_REJECTED_OR_CANCELLED = [APPROVAL_KEYS_BY_TOKEN[:approved], APPROVAL_KEYS_BY_TOKEN[:rejected], APPROVAL_KEYS_BY_TOKEN[:cancelled]]
  COMPLETED_APPROVAL_STATUS = [:approved,:rejected,:cancelled]
  APPROVALS_TYPE = ['tickets', 'itil_changes']

  APPROVALS_PATH_BY_CLASS = { "Helpdesk::Ticket" => "/helpdesk/tickets/", "Itil::Change" => "/itil/changes/", "Cmdb::Contract" => "/cmdb/contracts/" , "Cmdb::ContractRenewal" => "/cmdb/contracts/" , "Solution::Article" => "/a/solutions/articles/" }
  SUPPORT_PORTAL_APPROVAL_VIEWS = %w(pending historic)
  DEFAULT_APPROVAL_VIEW = 'pending'.freeze

  DEFAULT_APPROVAL_FILTER_VIEW = 'all'.freeze
  DEFAULT_APPROVAL_SORT_ORDER  = 'desc'.freeze
  DEFAULT_APPROVAL_SORT_BY_FIELD = 'created_at'.freeze
  ITIL_APPROVABLES = %w[Helpdesk::Ticket Itil::Change Helpdesk::ArchivedDB::Ticket Helpdesk::PostIncidentReport JourneyRequestActivity].freeze
  SUPPORT_PORTAL_APPROVABLES = %w[Helpdesk::Ticket Itil::Change Pom::PurchaseOrder ApprovalModuleMapping JourneyRequestActivity].freeze
  HOMEPAGE_DASHBOARD_APPROVABLES = ['Helpdesk::Ticket', 'Itil::Change', 'Helpdesk::PostIncidentReport']
  APPROVAL_FILTER = [
    ['ticket', ['Helpdesk::Ticket']],
    ['change', ['Itil::Change']],
    ['all', ['Helpdesk::Ticket', 'Itil::Change']]
  ]
  APPROVAL_SORT_ORDER = %w(asc desc).freeze
  APPROVAL_SORT_BY_FIELDS = %w(created_at priority status).freeze
  PRELOAD_APPROVAL_ASSOCIATIONS = [
    ['Helpdesk::Ticket', [:ticket_status, department: [:portal]]],
    ['Itil::Change', [:itil_module_status, department: [:portal]]]
  ]
  PRELOAD_APPROVAL_ASSOCIATIONS_BY_MODULE = Hash[Itil::Approval::PRELOAD_APPROVAL_ASSOCIATIONS.map { |i| [i[0], i[1]] } ]
  APPROVAL_FILTER_BY_KEY = Hash[APPROVAL_FILTER.map { |i| [i[0], i[1]] }]

  APPROVABLE_CENTRAL_MODELS = ['ApprovalModuleMapping'].freeze

  TABLE_NAMES_BY_CLASS = { "Helpdesk::Ticket" => "helpdesk_tickets", "Itil::Change" => "itil_changes" }

  TICKET_APPROVAL_TYPES = ["Helpdesk::Ticket", "Helpdesk::ArchivedDB::Ticket"]

  ALL_APPROVABLE_TYPES = ["Helpdesk::Ticket", "Itil::Change", "Solution::Article", "Pom::PurchaseOrder", "ApprovalModuleMapping"]

  NON_ITIL_TYPES_IN_MICROSERVICE = %w(Pom::PurchaseOrder ApprovalModuleMapping)

  NON_ITIL_TYPES = NON_ITIL_TYPES_IN_MICROSERVICE | %w(Solution::Article)

  #callbacks
  #regenerate_token can be removed and token column can be deprecated if all the token values are null
 
  before_update :regenerate_token, if: :token?
  before_save :set_delegatee_id, if: :delegate_required?
  before_save :set_triggered_at
  before_validation :member_email_presence, on: :create
  after_save :set_approvable_status
  after_commit :notify_watchers, on: [:create, :update], unless: :not_default_template?
  after_commit :notifying_approval_members, on: [:create, :update], if: :not_default_template?
  after_commit :cleanup_email_content, on: :destroy

  scope :active_approvals, -> { where(["approval_status != ?", APPROVAL_KEYS_BY_TOKEN[:cancelled]]) }
  scope :requested_approvals, -> { where(approval_status: APPROVAL_KEYS_BY_TOKEN[:requested]) }
  scope :peer_responded_approvals, -> { where(approval_status: APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }
  scope :responded_approvals, -> { where(approval_status: [APPROVAL_KEYS_BY_TOKEN[:approved], APPROVAL_KEYS_BY_TOKEN[:rejected]]) }
  scope :requested_and_peer_responded, -> { 
    where(["approval_status = ? OR approval_status = ?", APPROVAL_KEYS_BY_TOKEN[:peer_responded], 
      APPROVAL_KEYS_BY_TOKEN[:requested]]) 
  }
  scope :responded_approvals, -> { where(approval_status: [APPROVAL_KEYS_BY_TOKEN[:approved], APPROVAL_KEYS_BY_TOKEN[:rejected]]) }
  scope :nth_level, lambda { |level_id| where(level_id: level_id) }
  scope :all_approvals, lambda { |current_user_id| 
    where(["member_id = ? or delegatee_id = ?", current_user_id, current_user_id])
  }
  scope :newest, -> { order('created_at DESC') }

  scope :pending_solution_approvals, lambda { |current_user_id|
    all_approvals(current_user_id).requested_approvals.where(["approvable_type = ?", 'Solution::Article'])
  }
  scope :portal_pending_approvals, lambda { |current_user_id|
    all_approvals(current_user_id).requested_approvals.where(["approvable_type != ?", 'Solution::Article'])
  }
  scope :portal_historic_approvals, lambda { |current_user_id|
    all_approvals(current_user_id).responded_approvals.where.not(approvable_type: ['Solution::Article', 'Helpdesk::ArchivedDB::Ticket'])
  }

  scope :itil_approvals, lambda { |current_user_id = User.current&.id|
    all_approvals(current_user_id).where('approvable_type IN (?)', %w(Helpdesk::Ticket Itil::Change))
  }

  scope :agent_view_approvals, lambda { |current_user_id, approvable_type|
    all_approvals(current_user_id).where(approvable_type: approvable_type)
  }

  scope :ticket_approvals, lambda { |current_user_id = User.current&.id|
    all_approvals(current_user_id).where('approvable_type = ? ', 'Helpdesk::Ticket')
  }

  scope :itil_and_archived_approvals, lambda { |current_user_id = User.current&.id|
    all_approvals(current_user_id).where('approvable_type IN (?)', ITIL_APPROVABLES)
  }

  scope :level_less_than_eq_to, lambda { |level_id| where('level_id <= ?', level_id) }

  scope :by_service_id_or_id, lambda { |options = {}|
    where(service_id: options[:id]).presence || where(id: options[:id])
  }

  # NOTE: This scope for dev and stack env in which approval service is not enabled.
  strategic_scope :from_portal_workspaces
  scope :from_portal_workspaces_itsm, -> {
    return all if !Account.current.esm_multiple_portals_itsm? || Account.current.msp_enabled?
    return all if Portal.current_or_main.all_workspaces_mapped?
    workspace_ids = Portal.current_or_main.workspace_display_ids

    account_id = Account.current.id

    where(<<-SQL.squish, account_id, workspace_ids, account_id, workspace_ids, account_id, workspace_ids, account_id, workspace_ids)
      (approvable_type = 'Helpdesk::Ticket' AND EXISTS (
        SELECT 1 FROM helpdesk_tickets t
        WHERE t.id = itil_approvals.approvable_id AND t.account_id = ? AND t.workspace_id IN (?)
      ))
      OR (approvable_type = 'Itil::Change' AND EXISTS (
        SELECT 1 FROM itil_changes c
        WHERE c.id = itil_approvals.approvable_id AND c.account_id = ? AND c.workspace_id IN (?)
      ))
      OR (approvable_type = 'ApprovalModuleMapping' AND EXISTS (
        SELECT 1 FROM approval_module_mappings m
        WHERE m.id = itil_approvals.approvable_id AND m.account_id = ? AND m.workspace_id IN (?)
      ))
      OR (approvable_type = 'Pom::PurchaseOrder' AND EXISTS (
        SELECT 1 FROM purchase_orders p
        WHERE p.id = itil_approvals.approvable_id AND p.account_id = ? AND p.workspace_id IN (?)
      ))
    SQL
  }

  central_publishable central_target: :approval, blueprint: Itil::ApprovalBlueprint


  include Itil::SaveModelChanges
  include FsRabbitMq::Publisher

  def self.approval_file_name(account_id, approval_id)
    "emails/#{account_id}/approvals/#{approval_id}.txt"
  end

  def self.translate_approval_name(approval_type, locale = nil)
      I18n.t("itil.ticket.approvals.#{approval_type}", locale: locale) if approval_type.present? && !approval_type.eql?(:peer_responded)
  end

  def workspace
    approvable.try(:workspace) || account
  end

  def self.translate_approval_name_by_token(approval_type)
    approval_hash = {}
    approval_type.each{|key,value| approval_hash[key] =  value.present? ? I18n.t("itil.ticket.approvals.#{value}") : "" }
    approval_hash
  end

  def self.translate_approval_name_by_option(approval_type)
    approval_array = []
    approval_type.each{|obj|  approval_array << [(obj[0].present? ? I18n.t("itil.ticket.approvals.#{obj[0]}") : ""), obj[1]] }
    approval_array
  end

  def self.reverse_approval_key_value_pair
    approval_array = []
    APPROVAL_OPTIONS.each{|obj|  approval_array << [obj[1], I18n.t("itil.ticket.approvals.#{obj[0]}")] if obj[0].present? }
    approval_array
  end

  def self.translate_approval_type_name(approval_type)
    I18n.t("itil.ticket.approvals.#{APPROVAL_TYPE_NAMES_BY_KEY[approval_type]}")
  end

  def self.translate_status_by_key(status, locale = nil)
    translate_approval_name(APPROVAL_NAMES_BY_KEY[status || APPROVAL_KEYS_BY_TOKEN[:not_requested]], locale)
  end

  def self.translate_status_by_token(status)
    translate_approval_name(status)
  end

  def self.is_rejected_or_approved
    [APPROVAL_KEYS_BY_TOKEN[:approved],APPROVAL_KEYS_BY_TOKEN[:rejected]]
  end

  def self.decode_jwt_token(token, secret = Helpdesk::SECRET_2)
    jwt_hash = JWT.decode(token, secret) rescue false
    return jwt_hash if jwt_hash
    JWT.decode(token, Helpdesk::OLD_SECRET_2) rescue false
  end

  def generate_jwt_token(delegatee_id = false)
    # added approvable_type to ensure that P.O and secret group approvals
    # load fine as expected from approvals service
    payload = [id_with_fallback, delegatee_id, updated_at.to_i, approvable_type]
    JWT.encode(payload, Helpdesk::SECRET_2)
  end

  def generate_jwt_token_with_action(action)
    payload = [id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action], Account.current.id]
    JWT.encode(payload, Helpdesk::SECRET_2)
  end

  def regenerate_token
    self.token = nil
  end

  def set_delegatee_id
    self.delegatee_id = Itil::Delegation.current_delegation(self.member_id).try(:delegatee_id)
  end

  def notifying_approval_members
    return unless Account.current.parallel_approvals? && default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE
    if self.approvable.is_a?(Itil::Change)
      notification = EmailNotification::CAB_MEMBER_NOTIFICATION
    elsif self.approvable.is_a?(Pom::PurchaseOrder)
      notification = Itil::EmailNotificationConstants::REQUEST_FOR_PURCHASE_ORDER_APPROVAL
    else
      notification = EmailNotification::SERVICE_REQUEST_APPROVAL
    end
    Itil::Notifier.send_with_sidekiq(:notify_approval_member_for_non_default_template, self, notification, self.from, self.description, self.subject, self.default_template)
    Itil::Notifier.send_with_sidekiq(:notify_approval_member_delegatee, self, self.from, self.subject, self.default_template) if self.delegatee_id
  end

  def notify_watchers
    if approvable.is_a?(ApprovalModuleMapping)
      if (approval_requested? && is_approval_status_changed?) || @remainder
        actionable_method = approvable.action_type.to_s
        requested_for = account.technicians.find_by(id: approvable.actionable_data) if approvable.actionable_data
        group_name = approvable.actionable.name
        to_emails = member.emails
        changed_attributes = { performed_by: user , sandbox_enabled: false, requested_for: requested_for, group_name: group_name}
        if account.is_sandbox_account?
          changed_attributes[:sandbox_enabled] = true
          Sharding.select_shard_of(account.fetch_prod_account_id) do
            prod_account = Account.fetch_by_id(account.fetch_prod_account_id)
            changed_attributes[:prod_account_name] = prod_account.name
            changed_attributes[:prod_account_url] = prod_account.full_domain
          end
        end
        changed_attributes[:action_key] = "#{actionable_method}_approval_requested_info"
        changed_attributes[:additional_info] = "#{actionable_method}_approval_requested_additional_info"
        changed_attributes[:approval_url] = auth_url
        subject = "mailer_notifier.security_notification.#{actionable_method}_approval_requested_subject"
        notify_admins(self, subject, 'restricted_group_approval_requested_mail', changed_attributes, {to_emails: to_emails, group_name: group_name, requested_for: requested_for})
      end
    # when approval type change occurs we update all approvals statuses. All approvals in peer responded state should also be notified else the approver will have no knowledge on the ticket. 
    #Also created_at_changed? is used when approval type is anyone/majority and agent adds an approver to the ticket, the approval should be in peer_responded status and mail should be sent to the approver.
    elsif ( approval_requested? && is_approval_status_changed? ) || ( approval_peer_responded? && is_created_at_changed? ) || @remainder
      if self.approvable.is_a?(Solution::Article)
        Itil::Notifier.send_with_sidekiq(:article_approval_notification, self)
        Itil::Notifier.send_with_sidekiq(:article_approval_member_delegatee, self) if self.delegatee_id
      else
        approvable = self.approvable
        if approvable.is_a?(Itil::Change)
          notification = EmailNotification::CAB_MEMBER_NOTIFICATION
        elsif approvable.is_a?(Pom::PurchaseOrder)
          notification = Itil::EmailNotificationConstants::REQUEST_FOR_PURCHASE_ORDER_APPROVAL
        else
          notification = EmailNotification::SERVICE_REQUEST_APPROVAL
        end
        from = self.from
        email_content = self.email_content
        delegatee_id = self.delegatee_id
        Itil::Notifier.send_with_sidekiq(:notify_approval_member, notification, self, email_content, nil, from)
        Itil::Notifier.send_with_sidekiq(:notify_approval_member_delegatee, self, from) if delegatee_id
      end
    end
  end

  def set_triggered_at
    self.triggered_at = Time.zone.now if approval_status.eql?(APPROVAL_KEYS_BY_TOKEN[:requested]) && (approval_status_changed? || delegatee_id_changed?)
  end

  def to_liquid
    @itil_approval_drop ||= Itil::ApprovalDrop.new self
  end

  def url_protocol
    account.url_protocol
  end

  def skip_approvable_status_update?
    (approvable.is_a?(ApprovalModuleMapping) && approvable.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) || (approvable.is_a?(Itil::Change) && Thread.current[:workspace_evaluate_on].present? && approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
  end

  def set_approvable_status
    change_happened = false
    change_happened = saved_change_to_approval_status? || saved_change_to_approval_type?
    if change_happened
      return if skip_approvable_status_update?
      new_status = approvable_approval_status(self.approvable)
      if new_status != approvable.approval_status
        approval = self
        if approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] && approvable.is_a?(Helpdesk::Ticket)
          current_level_approvals = get_level_approvals(approvable)
          approval = current_level_approvals.select { |app| app.approval_status.eql?(new_status) }.max_by(&:updated_at)
        end
        approvable.set_approval_status(new_status, approval)
      end
    end
  end

  def cancelled_by?(current_user)
    current_user.privilege?(:admin_tasks) || ( self.approvable.is_a?(Itil::Change) && current_user.privilege?(:delete_changes))
  end

  def cancel!
    return false unless verify_approval_status
    update({approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], last_reminded_at: nil})
  end

  def send_reminder
    update({
      approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
      last_reminded_at: Time.now.utc,
      remainder: true
    })
  end

  def parent_type
    if self.approvable.is_a?(Helpdesk::Ticket)
      approvable.ticket_type
    else
      approvable.class.to_s.demodulize.titleize
    end
  end

  def can_be_approved_by?(current_user)
    current_user && ((current_user.id == self.member_id) || (current_user.id == self.delegatee_id))
  end

  def remainder= boolean_value
    @remainder = boolean_value
  end

  def system_changes= args
    @actor ||= Enrichment::Actor.new({
      type: args[:automation][:type],
      id: 0,
      name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
    })
    @central_changes ||= {}
    @central_changes[:system_changes] ||= []
    @central_changes[:system_changes].push(args[:rule])
  end

  def public_url(delegatee = false, host = nil, protocol = nil)
    host ||= self.approvable.portal_host
    protocol ||= self.account.url_protocol
    token = self.generate_jwt_token(delegatee)
    Rails.application.routes.url_helpers.public_approval_url(id: 'token', host: host, protocol: protocol, value: token)
  end

  def auth_url(delegatee = false, host = nil, protocol = nil)
    host ||= approvable.portal_host
    protocol ||= account.url_protocol
    token = generate_jwt_token(delegatee)
    Rails.application.routes.url_helpers.auth_approval_url(id: 'token', host: host, protocol: protocol, value: token)
  end

  def as_json(options = {})
    return super(options) unless options[:tailored_json].blank?
    json_hash = super(options)
    json_hash[:approvable_url] = public_url(delegatee_id.present? && delegatee_id == User.current.try(:id), options[:url_attr][:host], options[:url_attr][:protocol]) if options[:url_attr]
    json_hash
  end

  def approval_status_hash
    {
      id: approval_status,
      name: APPROVAL_TOKEN_BY_KEY[approval_status]
    }
  end

  def approval_type_hash
    {
      id: approval_type,
      name: APPROVAL_TYPE_NAMES_BY_KEY[approval_type]
    }
  end

  def remark_list
    remarks = []
    remark.reverse_each do |obj|
      delegate_id = obj[3] && obj[3][:delegatee_id]
      remarks << {
        status: obj[0],
        data: obj[1],
        updated_at: Time.zone.at(obj[2]),
        delegate_id: delegate_id, # We can remove delegate_id once mobile starts to consume delegatee object.
        delegatee: delegate_id.present? ? get_delegatee_details(delegate_id) : nil
      }
    end if remark.presence
    remarks
  end

  def get_delegatee_details(delegate_id)
    del_user = Account.current.all_users.where(id: delegate_id).first
    del_user.present? ? del_user.as_blueprint(view: :basic) : nil
  end

  def latest_remark
    remark.last[1] if remark.is_a?(Array) && remark.last&.second
  end

  def executed_at
    Time.zone.at(remark.last[2]) if remark.is_a?(Array) && remark.last&.third
  end

  def approval_level_status
    if approval_peer_responded? && !remark
      approval_status = APPROVAL_TYPE_NAMES_BY_KEY[(approval_type || APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone])].to_sym
      resp = get_nth_level_approval_status(approvable, level_id) if approval_status.eql?(:majority) || approval_status.eql?(:first_responder)
    end
    resp
  end

  def parse_model_changes(_changes)
    if _changes[:approval_status]
      _changes[:state] = [Enrichment::Constant::DONT_CARE_VALUE, Itil::Approval::translate_approval_name(APPROVAL_NAMES_BY_KEY[_changes[:approval_status].last])]
      _changes[:"#{approvable.central_v2_target}_status_token"] = [Enrichment::Constant::DONT_CARE_VALUE, APPROVAL_TOKEN_BY_KEY[_changes[:approval_status].last]]
      unless _changes[:approval_status].last.eql?(APPROVAL_KEYS_BY_TOKEN[:peer_responded])
        _changes[approvable.central_v2_target] = { approval_status: [Enrichment::Constant::DONT_CARE_VALUE, APPROVAL_TOKEN_BY_KEY[approvable.approval_status]] }
      end
    end

    _changes[:"#{approvable.central_v2_target}_status_token"] = [Enrichment::Constant::DONT_CARE_VALUE, APPROVAL_NAMES_BY_TOKEN[:requested]] if _changes[:remainder]

    _changes[:member_name] = [Enrichment::Constant::DONT_CARE_VALUE, _changes[:member_name]] if _changes[:member_name]
    _changes[:member_id] = [Enrichment::Constant::DONT_CARE_VALUE.to_i, _changes[:member_id]] if _changes[:member_id]
    _changes
  end

  def delegatee_token
    generate_jwt_token(true)
  end

  def approve!
    self.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    self.save
  end

  def rerequested?
    model_changes.dig(:approval_status).eql?(
        [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled],
         Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]])
  end

  def as_blueprint(view: :service_bot_notification, options: {})
    Itil::ApprovalBlueprint.render_as_json(self, view: view, options: options)
  end

  def collect_properties_v2(options = {})
    params = super(options)
    if destroyed?
      params.merge!(associations: blueprint.render_as_hash(self, view: :central_associations))
    end
    update_central_properties_polymorphic_key(params) if destroyed? && approvable_type == Archival::ArchivalConstants::ARCHIVAL_MAPPING_CLASS
    params
  end

  # Used for approval type column update on creation of new approval
  def push_to_central(params = {})
    @model_changes ||= {}
    @model_changes.merge!({ approval_type: [Enrichment::Constant::DONT_CARE_VALUE, approval_type] })
    collect_model_changes
    params.merge!(collect_properties_v2)
    push_to_central_v2(params)
  end

  def completed?
    APPROVAL_TOKEN_BY_KEY[approval_status].in?(COMPLETED_APPROVAL_STATUS)
  end

  def id_with_fallback
    service_id || id
  end

  def file_name
    Itil::Approval.approval_file_name(account_id, id_with_fallback)
  end

  private

  def collect_model_changes
    @collected_model_changes ||= (
      begin
        @model_changes ||= {}
        super()
        @central_changes.merge!({ member_id: member.id, member_name: member.name })
        @central_changes.merge!({:remainder => @remainder }) if instance_variable_defined?(:@remainder)
        @central_changes.merge!({ update_through_workflow: Thread.current[:workspace_evaluate_on].present? }) if approvable_type.eql?('Itil::Change') && @central_changes[:approval_status].present?
        if transaction_include_any_action?([:update])
          if approval_status_changed? and [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]].include?(approval_status) and ( !delegatee_id.blank?  && account.features_included?(:delegate_approvals) )
            @central_changes.update({
              :delegatee => {
                id: delegatee_id,
                name: delegatee.name
              }
            })
          end
        end

        if approvable_type.eql?('Helpdesk::Ticket') && @actor && Enrichment::Constant::AUTOMATION_NAME_BY_TYPES.include?(@actor.type)
          @central_changes[:misc_changes] ||= {}
          @central_changes[:misc_changes][:system_user_id] = Account.current.system_user_from_cache.id
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
      # to set `@collected_model_changes` 
      # to make sure collect_model_changes executes only once
      true
    )
  end

  def push_to_central_v2?
    ['Itil::Change', 'Helpdesk::Ticket', 'Solution::Article', 'ApprovalModuleMapping', 'Pom::PurchaseOrder', Archival::ArchivalConstants::ARCHIVAL_MAPPING_CLASS].include?(approvable_type)
  end

  def push_to_central_v2(params = collect_properties_v2)
    super(params)
    return unless APPROVABLE_CENTRAL_MODELS.include?(approvable_type) && !@remainder
    approvable&.push_actionable_to_central(self)
  end

  def member_email_presence
    self.member.has_email?
  end

  def delegate_required?
    #delegatee_id for article approvals is set during approval creation in controllers.
    !approvable_type.eql?("Solution::Article") && !approvable_type.eql?("ApprovalModuleMapping") && !delegatee_id && approval_requested? && account.features_included?(:delegate_approvals)
  end

  def not_default_template?
    Account.current.parallel_approvals? && default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE
  end

  def msteams_enabled?
    Account.current.installed_app_data(:msteams)
  end

  def self.as_blueprint(options)
    Itil::ApprovalBlueprint.render_as_json(where(nil), options)
  end

  def cleanup_email_content
    CloudAdapter::Storage.delete(file_name, S3_CONFIG[:bucket])
  end

  def verify_approval_status
    errors.add(:base, I18n.t('itil.ticket.approvals.already_responded')) and return false if Set[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]].include?(approval_status)
    return true
  end
end
