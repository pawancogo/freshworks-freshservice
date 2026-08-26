# frozen_string_literal: true
# rubocop:disable all
class ScheduleMigration
  include Itil::ScheduleConstants

  def self.migrate_schedule(schedule)
    period = schedule.period
    save_rs_context(schedule, period)
    convert_to_new_format(schedule, period)
  end

  def self.convert_to_new_format(schedule, period)
    schedule_data = schedule.schedule_data
    new_period_changes = Hash.new.with_indifferent_access
    new_schedule_changes = Hash.new.with_indifferent_access
    time_zone = schedule.user ? schedule.user.time_zone : Account.current&.time_zone
    user_time = schedule.created_at.in_time_zone(time_zone)
    new_schedule_changes[:frequency] = schedule.frequency
    new_period_changes[:schedule_data] ||= {}

    case schedule.frequency
    when FREQUENCY_KEYS_BY_TOKEN[:monthly]
      if schedule_data[:months]&.count != 12
        new_schedule_changes[:frequency] = FREQUENCY_KEYS_BY_TOKEN[:yearly]
        new_period_changes[:schedule_data].merge!(months: schedule_data[:months])
      else
        new_schedule_changes[:frequency] = FREQUENCY_KEYS_BY_TOKEN[:monthly]
        new_period_changes[:schedule_data].merge!(monthly_schedule_type: MONTHLY_SCHEDULE_TYPE["itil.schedule.relative.specific_day"])
      end
      new_period_changes[:schedule_data].merge!(on_date: schedule_data[:on_date])
    when FREQUENCY_KEYS_BY_TOKEN[:weekly]
      new_period_changes[:schedule_data] = { on_date: schedule_data[:on_date], days: schedule_data[:days] }
    end
    
    new_period_changes[:schedule_data].merge!(
      one_time_schedule_date: schedule_data[:one_time_schedule_date],
      every: "1",
      start_date: user_time,
      schedule_ends: schedule_data[:schedule_ends],
      hour: schedule_data[:hour],
      min: schedule_data[:min]
    )
    new_period_changes[:schedule_ends_on] = schedule.schedule_ends_on
    new_period_changes[:max_no_of_occurrences] = schedule.max_no_of_occurrences

    updated_data = { period_changes: new_period_changes, schedule_changes: new_schedule_changes }
    modify_data(schedule, schedule.period, updated_data)
  end

  def self.file_name(schedule_id, period_id = nil)
    period_id.present? ? "rs_migration/periods/#{Account.current&.id}_#{period_id}.txt" : "rs_migration/schedules/#{Account.current&.id}_#{schedule_id}.txt"
  end

  def self.save_rs_context(schedule, period)
    begin
      f_name = file_name(schedule.id)
      CloudAdapter::Storage.store(f_name, schedule.to_json, S3_CONFIG[:bucket])
    rescue => e
      Rails.logger.info "Error while saving the file - #{schedule.id} - #{e.message}"
      raise e
    end
    begin
      f_name = file_name(schedule.id, period.id)
      CloudAdapter::Storage.store(f_name, period.to_json, S3_CONFIG[:bucket])
    rescue => e
      Rails.logger.info "Error while loading / deleting the file - #{period.id} - #{e.message}"
      raise e
    end
  end

  def self.modify_data(schedule, period, updated_data)
    updated_data[:schedule_changes].each do |key, value|
      schedule.assign_attributes(key => value) if Itil::Schedule.attribute_names.include?(key.to_s)
    end
    updated_data[:period_changes].each do |key, value|
      period.assign_attributes(key => value) if Itil::SchedulePeriodic.attribute_names.include?(key.to_s)
    end
    schedule.period = period
    schedule.save(validate: false)
  end
end

# Usage :
# To do a migration
#   Set account and make current tenant
#   Iterate all schedules for the account 
#   Sample usage : ScheduleMigration.migrate_schedule(schedule)

account_id = 1
Sharding.select_shard_of(account_id) do
  account = Account.find(account_id).make_current
  ActsAsTenant.current_tenant = account
  account.schedules.try(:each) { |schedule| ScheduleMigration.migrate_schedule(schedule) }
  Account.reset_current
  ActsAsTenant.current_tenant = nil
end
# rubocop:enable all