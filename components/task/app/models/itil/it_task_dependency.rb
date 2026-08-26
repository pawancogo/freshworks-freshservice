class Itil::ItTaskDependency < ApplicationRecord
  include ::UtilityConcerns::CentralService
  self.table_name = 'itil_task_dependencies'
  DEPENDENCY_TYPES = {no_dependency: 0, finish_to_start: 1}
  # modes within each of the dependency type
  DEPENDENCY_MODES = {no_dependency: 0, default_finish_to_start: 1, completed_finish_to_start: 2}
  belongs_to_account
  belongs_to :taskable, polymorphic: true
  alias_attribute :tasks_dependency_type, :dependency_type
  attr_accessor :dependency_mode
  central_publishable

  before_save :store_dependency_type_changes
  after_commit :notify_dependency_modification, if: -> { @dependency_type_changed }

  def no_dependency?
    dependency_type == DEPENDENCY_TYPES[:no_dependency]
  end

  def finish_to_start_dependency?
    dependency_type == DEPENDENCY_TYPES[:finish_to_start]
  end

  private

  def push_to_central_v2?
    taskable.present?
  end

  def push_to_central_v2
    generate_event_id
    collect_model_changes
    super(taskable_central_params)
  end

  def collect_model_changes
    @collected_model_changes ||= begin
      super()
    rescue => err
      Rails.logger.error("Error while collecting Itil::ItTaskDependency model changes #{err.inspect}")
      @central_changes = nil
    end
  end

  def taskable_central_params
    params = taskable.collect_properties_v2
    params[:central_changes][:model_changes] = @central_changes.except(:updated_at)
    params[:central_properties].merge!(tasks_dependency_mode: dependency_mode) if dependency_mode.present?
    params
  end

  def store_dependency_type_changes
    @dependency_type_changed = dependency_type_changed?
  end

  def notify_dependency_modification
    notification_type = Itil::EmailNotificationConstants.const_get("#{taskable_type.demodulize.upcase}_TASK_DEPENDENCY_MODIFICATION")
    Itil::Notifier.send_with_sidekiq(:notify_task_dependency_modification, notification_type , taskable) if taskable.owner && notify_agent_enabled?(notification_type)
  end

  def notify_agent_enabled?(notification_type)
    workspace = Workspace.current_workspace(try(:workspace_id))
    workspace.email_notifications.find_by(notification_type: notification_type).agent_notification?
  end
end
