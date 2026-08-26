class Helpdesk::ScheduledTask
  module Validations
    extend ActiveSupport::Concern
    include ::HelpdeskReports::Helper::PlanConstraints

    included do
      validates_inclusion_of :status, :in => ::Helpdesk::ScheduledTask::Constants::STATUS_TOKEN_TO_NAME.keys
      validates_inclusion_of :frequency, :in => ::Helpdesk::ScheduledTask::Constants::FREQUENCY_TOKEN_TO_NAME.keys, :allow_nil => true
      validates_inclusion_of :day_of_frequency, :in => 0..31, :allow_nil => true
      validates_inclusion_of :repeat_frequency, :in => 1..30, :allow_nil => true
      validates_inclusion_of :minute_of_day, :in => 0..1440, :allow_nil => true

      validate :scheduled_reports_constraints, on: :create, if: :itil_scheduled_report?
      validate :scheduled_reports_constraints, on: :update, if: Proc.new {|record| record.itil_scheduled_report? && record.send(:inactive_to_active?) }
      validate :scheduled_reports_frequency, if: :itil_scheduled_report?
    end

    private

    def scheduled_reports_constraints
      itil_custom_report_module_type = self.schedulable.module_name
      if max_limits_by_account?(:itil_scheduled_report, itil_custom_report_module_type)
        errors.add(:constraints, 
          I18n.t('custom_reports.scheduled_reports.schedule_dialog.errors.acc_max_limit', 
          count: max_limit(:itil_scheduled_report, :account, itil_custom_report_module_type)))
      end
    end

    def scheduled_reports_frequency
      unless allowed_frequencies.include?(frequency)
        errors.add(:constraints, I18n.t('custom_reports.scheduled_reports.schedule_dialog.errors.invalid_frequency'))
      end
    end

    def allowed_frequencies
      #Includes daily, weekly & monthly
      ::Helpdesk::ScheduledTask::Constants::FREQUENCY_TOKEN_TO_NAME.keys.last(3)
    end

    def inactive_to_active?
      ::Helpdesk::ScheduledTask::Constants::INACTIVE_STATUS.include?(status_was) && !::Helpdesk::ScheduledTask::Constants::INACTIVE_STATUS.include?(status)
    end
  end
end
