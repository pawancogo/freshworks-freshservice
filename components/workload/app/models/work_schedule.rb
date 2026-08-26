# frozen_string_literal: true

class WorkSchedule < ApplicationRecord
  include Workload::ClearAgentsCacheHelper
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  belongs_to_account

  belongs_to :business_calendar
  has_many :users

  validates :name, :business_calendar_id, presence: true
  validates_uniqueness_of :name, scope: :account_id
  validate :validate_business_calendar?, if: :business_calendar_id_changed?
  validate :restrict_default_work_schedule, on: %i[update], if: -> { changes.present? || removed_members.present? }

  attr_accessor :added_members, :removed_members

  scope :default, -> { where(is_default: true) }
  before_destroy :before_destroy_restrict_default_work_schedule
  after_commit :handled_members_update, on: %i[create update]
  after_commit :move_users_to_default, on: [:destroy]
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }
  alias_attribute :configuration_label, :name
  after_commit :update_dependency_im_configuration, on: %i(create update)
  after_commit :handle_after_commit_callbacks

  def sync_associated_agents_to_central
    ::Workschedule::SyncAgentsToCentral.new(work_schedule: self).call
  end

  def trigger_callbacks
    update_calendar_timescores
  end

  private

  def validate_business_calendar?
    return if account.business_calendar.find_by(id: business_calendar_id).present?
    errors.add(:base, I18n.t("activerecord.errors.messages.invalid_business_calendar"))
  end

  def handled_members_update
    add_members_to_work_schedule if added_members.present?
    remove_members_from_work_schedule if removed_members.present?
    clear_agents_cache if added_members.present? || removed_members.present?
  end

  def add_members_to_work_schedule
    Account.current.all_users.update_all_in_batches({ work_schedule_id: id }, { id: added_members }, update_batch_agent_options)
  end

  def remove_members_from_work_schedule
    Account.current.all_users.update_all_in_batches({ work_schedule_id: Account.current.default_work_schedule.id }, { id: removed_members }, update_batch_agent_options)
  end

  def move_users_to_default
    Account.current.all_users.update_all_in_batches({ work_schedule_id: Account.current.default_work_schedule.id }, { work_schedule_id: id }, update_batch_agent_options)
    clear_agents_cache
  end

  def handle_after_commit_callbacks
    ::Workschedule::CallbacksHandler.new(work_schedule: self, action: transaction_type).execute
  end

  def update_calendar_timescores
    ::Workschedule::CalendarTimescoreUpdater.new(work_schedule: self, action: :update).call
  end

  def clear_agents_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, Account.current.id))
    clear_agent_groups_from_cache
  end

  def restrict_default_work_schedule
    return unless is_default?

    errors.add(:base, I18n.t('activerecord.errors.models.work_schedule.default_cannot_be_updated'))
    false
  end

  def before_destroy_restrict_default_work_schedule
    return unless is_default?

    errors.add(:base, I18n.t('activerecord.errors.models.work_schedule.default_cannot_be_updated'))
    throw(:abort)
  end

  def config_module_type
    :WorkScheduleConfiguration
  end

  def update_dependency_im_configuration
    handle_configuration_on_update
  end

  def update_batch_agent_options
    {
      exec_method_name: { update_timestamp_and_push_to_central: nil,  update_user_work_schedule_im_dependencies: nil },
      exec_method_relation: 'agent',
      exec_method_class: Agent,
      select: %w[users.id],
    }
  end
end
