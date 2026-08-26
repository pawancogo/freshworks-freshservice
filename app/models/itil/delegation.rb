class Itil::Delegation < ApplicationRecord
	
  include ::UtilityConcerns::CentralService

  self.table_name = "itil_delegations"
  self.primary_key = :id
  
	belongs_to_account
	
  belongs_to :user, class_name: "User", foreign_key: 'user_id'
  belongs_to :delegatee, -> { select("id, name, email, time_zone, string_uc02") }, class_name: "User", foreign_key: 'delegatee_id'

  xss_sanitize only: [:notes], plain_sanitizer: [:notes]

	scope :overdue_inside, lambda { |start, stop|
    where(["(DATEDIFF(itil_delegations.start_date,?) * DATEDIFF(?,coalesce(itil_delegations.end_date, ?))) >= 0", 
      stop, start, start.next])
  }

  validates_presence_of :user_id, :delegatee_id, :account_id

  before_update :remove_enqueued_job
	after_save :notify_delegatee, :enqueue_job
	after_commit :destroy_delegatee_id, :remove_enqueued_job, on: :destroy

  central_publishable central_target: :delegation, blueprint: Itil::DelegationBlueprint

  def self.current_delegation(user_id)
    Account.current.delegations.select("id, delegatee_id, start_date, end_date").where(['(start_date <= ?) and (? <= end_date or end_date is ?) and user_id = ?', 
      Time.zone.now.to_fs(:db), Time.zone.now.to_fs(:db), nil, user_id]).first
  end

  def in_delegatee_time_zone(time, time_zone)
      return "" unless time
      time = time.in_time_zone(time_zone)
      time.strftime(account.date_type(:short_day_with_time_and_zone))
  end

  def parse_model_changes(changes)
    changes.slice(:delegatee_id, :notes, :start_date, :end_date)
  end

  def as_blueprint(view: :support)
    Itil::DelegationBlueprint.render_as_json(self, view: view)
  end

  def collect_properties_v2(options = {})
    original_id = Current.original_user
    original_name = Account.current.technicians.select(:name, :string_uc02).find_by(id: original_id)&.name
    @actor = Enrichment::Actor.new({id: original_id, name: original_name, original_user_id: original_id, original_user_name: original_name})
    super(options)
  end

  private

  def destroy_delegatee_id
		account.renewals.where(["approver_id = ? and delegatee_id = ?", self.user_id, self.delegatee_id]).update_all({:delegatee_id => nil})
    SidekiqWorker.enqueue(DeleteDelegateeAssociations, {user_id: user_id, delegatee_id: delegatee_id})
    update_in_approval_service? ? update_approvals_in_service : account.approvals.update_all_in_batches({ delegatee_id: nil }, ["member_id = ? and delegatee_id = ?", user_id, delegatee_id], { exec_method_name: { push_to_central_v2: nil }})
	end

  def update_in_approval_service?
    Account.current.approvals_writes_to_service? || Account.current.advanced_time_tracking?
  end

  def update_approvals_in_service
    params = {
      filter_attributes: {
        member_id: user_id,
        delegatee_id: delegatee_id
      },
      values_to_update: {
        delegatee_id: nil
      }
    }
    ::Approval::ApprovalActionService.call(params: params, action: :bulk_update_approvals)
  end

	def notify_delegatee
    Itil::Notifier.send_with_sidekiq(:notify_delegatee, self)
  end

  # collect_model_changes will be taken from central_service
  # No additional transformation needed in model

  def enqueue_job
    if self.end_date
      args = {method: "enque_job".freeze , id: id , scheduled_time: end_date.iso8601 , user_id: user_id , partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id , to_invoke: 'delegate_deletion'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
  end

  def remove_enqueued_job
    # need to maintain both till migration will be completed to remove completly from scheduled set
    scheduled_set = Sidekiq::ScheduledSet.new
    entry_in_ss = scheduled_set.detect { |delayed_job|  delayed_job.item["class"] == "DelegateDeletion".freeze && delayed_job.item["account_id"] == account_id && delayed_job.args[0] && delayed_job.args[0]["delegate_id"] == id }
    if entry_in_ss
      entry_in_ss.delete
    else
      args = {method: "deque_job".freeze, id: id, partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'delegate_deletion'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
  end

  def push_to_central_v2?
    true
  end
end