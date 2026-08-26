# frozen_string_literal: true

module Helpdesk
  class PostIncidentReport < ::ApplicationRecord
    include ::UtilityConcerns::CentralService
    include RedisDisplayId::Enabler
    include Workspace::Migration::TicketDataMigrationService
    include ::SearchConcerns::Esv2CentralSync
    include Itil::ApprovalActions
    include Itil::PirApprovalMechanism
    include ::Ticket::ContentChangeStateTransition
    include Itil::ApprovalModelMethods
    include ::Ticket::PostIncidentReport::RtsEventSender
    include HashUtil

    handle_record_not_unique(index: 'index_post_incident_report_on_acc_id_ticket_id', message: { ticket_id: :taken })

    concerned_with :central_v2_methods

    include ::Helpdesk::PostIncidentReport::CentralV2Methods

    enable_redis_display_id key_proc: Proc.new {
      "#{$redis_namespace}:#{Redis::RedisKeys.key(:post_incident_report_display_id, Account.current.id)}"
    }

    # belongs to associations
    belongs_to_account

    belongs_to :ticket, class_name: 'Helpdesk::Ticket', inverse_of: :post_incident_report

    belongs_to :user, foreign_key: :updated_by, inverse_of: :post_incident_reports

    belongs_to :requester_only_fetch_name, -> { only_essential_info }, class_name: 'User', foreign_key: :updated_by

    belongs_to :workspace, primary_key: :display_id, inverse_of: :post_incident_reports

    belongs_to :post_incident_report_template, inverse_of: :post_incident_reports

    # PIR Sharing associations
    has_many :sharers, -> { where(module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]) },
             class_name: 'Itil::Sharer',
             foreign_key: :module_id,
             dependent: :destroy

    has_many :shared_users, -> { users }, through: :sharers, source: :user

    enum state: { draft: 1, published: 2 }

    # Add approval columns (read-only for PIR API, managed by separate approval API)
    enum approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN, _prefix: true, _default: :not_requested

    scope :permissible, lambda { |user|
      joins(:ticket)
      .where(Helpdesk::Ticket.permissible_query(user))
    }

    # Sanitizations
    xss_sanitize only: [:subject], plain_sanitizer: :subject

    # validations
    validates :ticket_id, :subject, :updated_by, presence: true, on: :create

    attr_accessor :content_html, :content_html_changed, :status_approval, :skip_workflow_execution
    alias_method :content_html_changed?, :content_html_changed

    # Configure content change auto-transition
    auto_transition_on_content_change target_state: :draft,
                                     content_attributes: %w[subject is_related_incident_enabled]

    # callbacks
    before_update :set_access_token, if: :publishing?
    before_update :set_updated_at, if: :only_content_html_changed?
    before_update :set_updated_by, if: -> { updated_by == Account.current.system_user_from_cache.id }
    after_commit :store_message_to_s3, on: [:create, :update], if: :content_html_changed?
    after_commit :remove_message_from_s3, on: :destroy
    after_commit :move_content_html, on: :update, if: :saved_change_to_workspace_id?
    after_commit :reindex_ticket, on: [:create, :update, :destroy], if: -> { ticket.persisted? && (created_or_destroyed? || saved_change_to_state?) }
    after_commit :unschedule_delete_job, on: [:update, :destroy], if: -> { system_user_modified? || destroyed? }

    # PIR-specific RTS events (when approvals feature is enabled)
    after_commit -> { send_pir_event_to_rts(:created) }, on: :create
    after_commit -> { send_pir_event_to_rts(:updated) }, on: :update
    after_commit -> { send_pir_event_to_rts(:deleted) }, on: :destroy

    # Auto-revoke all sharers when PIR moves from published to draft
    # Uses tracking: :saved for after_commit context (saved_change_to_state?)
    after_commit :revoke_all_sharers_on_unpublish, on: :update,
                 if: -> { state_changed_from_published_to_draft?(tracking: :saved) }

    central_publishable  blueprint: ::Ticket::PostIncidentReportBlueprint, central_target: :post_incident_report

    # memoization will help in controller and bluprinter to avoid duplicate s3 reads.
    def content_html
      @content_html ||= begin
        json_data = CloudAdapter::Storage.read(s3_msg_path, S3_CONFIG[:post_incident_reports_bucket])
        parsed_data = JSON.parse(json_data)
        parsed_data['msg']
      end
    end

    def content_html=(value)
      self.content_html_changed = true
      @content_html = value
    end

    def human_display_id
      "PIR-#{display_id}"
    end

    # schedule PIR delete job in kairos
    def schedule_delete_job
      args = get_kairos_args('delete_pir')
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end

    # unschedule PIR delete job in kairos
    def unschedule_delete_job
      args = get_kairos_args('delete_pir', 'deque_job')
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end

    def related_incident_enabled?
      is_related_incident_enabled.to_i == 1
    end

    def to_liquid
      @post_incident_report_drop ||= Helpdesk::PostIncidentReportDrop.new(self)
    end

    def add_approvers_to_cc(member_emails)
      ##
    end

    def reply_email_config
      account.primary_email_config
    end

    # Returns state as hash with id and name for API/blueprint
    def state_hash
      {
        id: state_before_type_cast,
        name: state&.humanize || 'Unknown'
      }
    end

    private

    def store_message_to_s3
      CloudAdapter::Storage.store(s3_msg_path, JSON.generate({ msg: content_html }), S3_CONFIG[:post_incident_reports_bucket])
    end

    def remove_message_from_s3
      CloudAdapter::Storage.delete(s3_msg_path, S3_CONFIG[:post_incident_reports_bucket])
    end

    def move_content_html
      old_s3_path = s3_msg_path(workspace_id: workspace_id_before_last_save)
      new_s3_path = s3_msg_path
      SidekiqWorker.enqueue(::MoveS3DataWorker,  { old_s3_path: old_s3_path, new_s3_path: new_s3_path, old_bucket: S3_CONFIG[:post_incident_reports_bucket], new_bucket: S3_CONFIG[:post_incident_reports_bucket]})
    end

    def s3_msg_path(account_id: self.account_id, workspace_id: self.workspace_id, ticket_id: ticket.id, id: self.id)
      ::Ticket::PostIncidentReport::Constants.object_path(account_id: account_id, workspace_id: workspace_id, ticket_id: ticket_id, id: id)
    end

    # Updates the updated_by as current user only if it is created by system(Freddy)
    def set_updated_by
      self.updated_by = User.current.id
    end

    def set_updated_at
      self.updated_at = Time.current
    end

    def only_content_html_changed?
      content_html_changed? && changes_to_save.blank?
    end

    def system_user_modified?
      (previous_changes.include?('updated_by') && previous_changes['updated_by'].first == Account.current.system_user_from_cache.id && previous_changes['updated_by'].last != Account.current.system_user_from_cache.id)
    end

    def created_or_destroyed?
      id_previously_changed? || destroyed?
    end

    def get_kairos_args(job_name, required_action = 'enque_job')
      { method: required_action.freeze, id: id, partition: KairosWrapper::LOW_RPM }.tap do |args|
        args[:webhook_params] = { account_id: account_id, to_invoke: job_name }
        args[:scheduled_time] = ::Ticket::PostIncidentReport::Constants::FREDDY_PIR_RETENTION_PERIOD.hours.from_now.iso8601 if required_action.eql?('enque_job')
      end
    end

    def reindex_ticket
      ticket.update_es_index(true)
    end

    # Pushing only PIR display id in ticket model changes for RTS to work, other attributes are present in the association
    def push_ticket_to_central
      ticket.send(:push_to_central_v2, ticket_central_params)
    end

    def model_change_payload
      {
        post_incident_report: {
          association_action => {
            id: display_id
          }
        }
      }
    end

    def association_action
      if transaction_include_any_action?([:destroy])
        :removed
      elsif transaction_include_any_action?([:create])
        :added
      else
        :updated
      end
    end

    def ticket_central_params
      ticket.collect_properties_v2.tap do |props|
        props[:central_changes][:model_changes] = model_change_payload
      end
    end

    def set_access_token
      return if access_token.present?
      self.access_token = digest_hash("#{Time.now.to_f} #{Random.rand(100)}", Helpdesk::SECRET_2)
    end

    def publishing?
      state_changed? && published?
    end

    # Revoke all sharers when PIR moves from published to draft
    def revoke_all_sharers_on_unpublish
      ::Ticket::PirRevokeAllService.new(pir: self, revoked_by: Account.current.system_user_from_cache, auto_revoked: true).call
    end
  end
end
