# frozen_string_literal: true

class ConvertSchTriggerSchTimeToDatetime < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          Rails.logger.info "[Account: #{account.id}] Processing Account: #{account.id} (#{account.name})"
          # Find all scheduled survey triggers for this account
          scheduled_triggers = account.survey_triggers.scheduled
          Rails.logger.info "[Account: #{account.id}] Found #{scheduled_triggers.count} scheduled triggers"
          next if scheduled_triggers.count == 0
          # Process in batches
          scheduled_triggers.find_in_batches(batch_size: 100) do |batch|
            batch.each do |trigger|
              begin
                migrate_single_trigger(trigger, account)
              rescue => e
                Rails.logger.error "[Account: #{account.id}] ERROR migrating trigger #{trigger.id}: #{e.message}"
              end
            end
          end
        rescue => e
          Rails.logger.error "[Account: #{account.id}] ERROR processing account #{account.id}: #{e.message}"
        end
      end
    end
  end

  def self.down
    # This migration is not reversible as it converts time format to datetime format
    # Reversing would require additional logic to convert back to time format
    raise ActiveRecord::IrreversibleMigration, 'Cannot reverse scheduled_time migration'
  end

  private

  def self.migrate_single_trigger(trigger, account)
    # Get the current schedule_time
    schedule_config = trigger.config&.dig('schedule')
    return unless schedule_config && schedule_config['schedule_time']
    current_schedule_time = schedule_config['schedule_time']
    # Check if it's already in datetime format (contains 'T')
    if current_schedule_time.include?('T')
      Rails.logger.info "[Account: #{account.id}] Trigger #{trigger.id}: Already in datetime format, skipping"
      return
    end
    # Check if it's in the old time format (HH:MM)
    unless current_schedule_time.match?(/^\d{1,2}:\d{2}$/)
      Rails.logger.info "[Account: #{account.id}] Trigger #{trigger.id}: Invalid time format '#{current_schedule_time}', skipping"
      return
    end
    # Get the user who created the trigger
    user = User.find_by(id: trigger.created_by)
    timezone = user&.time_zone || account.time_zone || 'UTC'
    Rails.logger.info "[Account: #{account.id}] Trigger #{trigger.id}: Converting '#{current_schedule_time}' using timezone '#{timezone}'"
    # Convert time to datetime
    begin
      # Parse the time (HH:MM)
      hour, minute = current_schedule_time.split(':').map(&:to_i)
      # Create a datetime for today with the specified time in the user's timezone
      time_zone = ActiveSupport::TimeZone[timezone]
      today = time_zone.today
      converted_datetime = time_zone.local(today.year, today.month, today.day, hour, minute)
      # Format as ISO8601 with timezone offset
      new_schedule_time = converted_datetime.strftime('%Y-%m-%dT%H:%M:%S%:z')
      # Update the config
      new_config = trigger.config.deep_dup
      new_config['schedule']['schedule_time'] = new_schedule_time

      minutes_to_add = hour * 60 + minute

      # Update start_date if present
      if schedule_config['start_date']
        # Parse the existing start_date
        start_date_local = Time.zone.parse(schedule_config['start_date'])
        # Add the minutes from the schedule_time to the existing time
        updated_start_date_local = start_date_local + minutes_to_add.minutes
        # Convert to UTC and format with 'Z'
        new_config['schedule']['start_date'] = updated_start_date_local.utc.strftime('%Y-%m-%dT%H:%M:%SZ')
      end

      # Update end_date if present
      if schedule_config['end_date']
        # Parse the existing end_date
        end_date_local = Time.zone.parse(schedule_config['end_date'])
        # Add the minutes from the schedule_time to the existing time
        updated_end_date_local = end_date_local + minutes_to_add.minutes
        # Convert to UTC and format with 'Z'
        new_config['schedule']['end_date'] = updated_end_date_local.utc.strftime('%Y-%m-%dT%H:%M:%SZ')
      end

      # Update the trigger
      trigger.config = new_config
      trigger.migrated_trigger = true
      # Save the trigger (this will not trigger update_channels callback)
      if trigger.save
        Rails.logger.info "[Account: #{account.id}] Trigger #{trigger.id}: Successfully migrated to '#{new_schedule_time}'"
      else
        Rails.logger.error "[Account: #{account.id}] Trigger #{trigger.id}: Failed to save - #{trigger.errors.full_messages.join(', ')}"
      end
    rescue => e
      Rails.logger.error "[Account: #{account.id}] Trigger #{trigger.id}: Error converting time - #{e.message}"
    end
  end
end
