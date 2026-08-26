# frozen_string_literal: true
module Change
  class RecurrenceWindow < BaseWorker

    include Change::ChangeWindowHelper

    sidekiq_options queue: :change_window

    def perform args
      @item = current_account.change_windows.find(args[:window_id])
      @event = @item.change_event
      @repeat_info = @event.repeat_info
      @user = args[:user_id]
      @meta = args[:meta]
      operation = args[:operation]
      safe_send(operation)
      safe_send("#{operation}_cab_reminders", @event) if @item.cab_meeting?
    end

    private

    def current_account
      Account.current
    end

    def update
      return if @item.cab_meeting? && @meta["update_type"].eql?("curr_event")
      window_list = []
      old_count = 0
      windows = @event.change_windows.where.not(id: @item.id).order(:start_time)
      windows.each {|window| (window.start_time < @item.start_time) ? (old_count += 1) : (window_list << window) }
      diff = @item.end_time - @item.start_time
      ActiveRecord::Base.transaction do
        occurrences(old_count).each do |start_time|
          end_time = start_time+diff
          item = window_list.delete_at(0)
          item.present? ? save_window(item, start_time, end_time) : create_window(start_time, end_time)
        end
        window_list.each(&:destroy)
      end
    end

    def create
      diff = @item.end_time - @item.start_time
      ActiveRecord::Base.transaction do
        occurrences(0).each do |start_date|
          create_window(start_date, start_date+diff)
        end
      end
    end

    def delete
      ActiveRecord::Base.transaction do
        event = @item.change_event
        windows = event.change_windows.where("start_time >= ?", @item.start_time.to_fs(:db)).order(:start_time)
        windows.destroy_all
        event.destroy if event.change_windows.reload.empty?
      end
    end

    def occurrences(count)
      repeat_info = @event.repeat_info
      return [] unless repeat_info
      ends_on = repeat_info["ends_on"]
      count_limit = repeat_info["occurrence_count"]
      frequency = repeat_info["frequency"]
      count_limit = count_limit - count if count_limit
      schedule = IceCube::Schedule.new(@item.start_time.in_time_zone(current_time_zone))
      rule = IceCube::Rule.safe_send(frequency, repeat_info["interval"])
      ends_on.present? ? rule.until(ends_on) : rule.count(count_limit)
      rule.day(repeat_info["day_list"]) if frequency.eql?("weekly")
      schedule.add_recurrence_rule rule
      schedule.all_occurrences.select{|date| date > @item.start_time.in_time_zone(current_time_zone)}
    end

    def create_window(start_time, end_time)
      window = current_account.change_windows.new
      save_window(window, start_time, end_time)
    end

    def save_window(item, start_time, end_time)
      item.name = @item.name
      item.description = @item.description
      item.start_time = start_time
      item.end_time = end_time
      item.user_list = @item.user_list
      item.change_event_id = @event.id
      item.last_updated_by = @user
      item.workspace_id = @item.workspace_id
      item.alert_suppression = @item.alert_suppression
      item.save
    end

    def current_time_zone
      @item.last_updated_by ? User.find(@item.last_updated_by).time_zone : current_account.time_zone
    end

  end
end
