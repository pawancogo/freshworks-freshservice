# rubocop:disable all
class ScheduleMigration
  include Itil::ScheduleConstants

  def self.file_name(schedule_id, period_id = nil)
    period_id.present? ? "rs_migration/periods/#{Account.current&.id}_#{period_id}.txt" : "rs_migration/schedules/#{Account.current&.id}_#{schedule_id}.txt"
  end

  def self.load_rs_context(schedule_id, period_id)
    schedule_data = nil
    period_data = nil
    return { schedule_data: schedule_data, period_data: period_data } if schedule_id.blank? || period_id.blank?
    begin
      f_name = file_name(schedule_id)
      schedule_data = JSON.load(CloudAdapter::Storage.read(f_name, S3_CONFIG[:bucket]))
      delete_rs_context(f_name)
    rescue => e
      Rails.logger.info "Error while loading / deleting the file - #{schedule_id} - #{e.message}"
    end
    begin
      f_name = file_name(schedule_id, period_id)
      period_data = JSON.load(CloudAdapter::Storage.read(f_name, S3_CONFIG[:bucket]))
      delete_rs_context(f_name)
    rescue => e
      Rails.logger.info "Error while loading / deleting the file - #{period_id} - #{e.message}"
    end
    { schedule_data: schedule_data, period_data: period_data }
  end

  def self.delete_rs_context(f_name)
    CloudAdapter::Storage.delete(f_name, S3_CONFIG[:bucket])
  end

  def self.convert_to_old_format_using_s3(schedule, period)
    rs_content = load_rs_context(schedule.id, period.id)
    return convert_to_old_format(schedule, period) unless (rs_content[:schedule_data].present? && rs_content[:period_data].present?)
    rs_content.each do |key, value|
      if key == :schedule_data
        schedule_data = ActiveSupport::HashWithIndifferentAccess.new(value["schedule"])
        schedule_data.each do |key, value|
          schedule.assign_attributes(key => value) if schedule.respond_to?(key)
        end
        schedule.save(validate: false)
      else
        period_data = ActiveSupport::HashWithIndifferentAccess.new(value["schedule_periodic"])
        period_data.each do |key, value|
          period.assign_attributes(key => value) if period.respond_to?(key)
        end
        period.save(validate: false)
      end
    end
  end

  def self.convert_to_old_format(schedule, period)
    old_period_changes = period.as_json["schedule_periodic"].with_indifferent_access
    old_schedule_changes = schedule.as_json["schedule"].with_indifferent_access
    if schedule.frequency == FREQUENCY_KEYS_BY_TOKEN[:yearly]
      old_schedule_changes[:frequency] = FREQUENCY_KEYS_BY_TOKEN[:monthly]
    end
    old_period_changes[:schedule_data].delete(:every)
    old_period_changes[:schedule_data].delete(:start_date)
    updated_data = { period_changes: old_period_changes, schedule_changes: old_schedule_changes }
    modify_data(schedule, period, updated_data)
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

  def self.reverse_migrate_schedule(schedule, from_s3)
    period = schedule.period
    from_s3 ? convert_to_old_format_using_s3(schedule, period) : convert_to_old_format(schedule, period)
  end
end

# Usage :
# To do a reverse migration with data fetched from S3
#   Set account id 
#   Set from_s3 to true
#   Sample usage : ScheduleMigration.reverse_migrate_schedule(schedule, true)
# To do a reverse migration without data fetched from S3
#   Set account id 
#   Set from_s3 to false
#   Sample usage : ScheduleMigration.reverse_migrate_schedule(schedule, false)

account_id = 1
from_s3 = false
Sharding.select_shard_of(account_id) do
  account = Account.find(account_id).make_current
  ActsAsTenant.current_tenant = account
  account.schedules.try(:each) { |schedule| ScheduleMigration.reverse_migrate_schedule(schedule, from_s3) }
  Account.reset_current
  ActsAsTenant.current_tenant = nil
end
# rubocop:enable all
