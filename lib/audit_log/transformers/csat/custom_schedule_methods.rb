# frozen_string_literal: true
module AuditLog
  module Transformers
    module Csat
      module CustomScheduleMethods
        include DateTimeFormatter

        def process_create_schedule(state_change, schedule_changes)
          if state_change[:frequency] == ::Csat::Constants::WEEKS
            schedule_changes << Array.wrap(translate('create.with_week', { interval: state_change[:interval], frequency: state_change[:frequency], day_list: format_day_list(state_change[:day_list]), schedule_time: format_time_to_user_time(state_change[:schedule_time]) }))
          else
            schedule_changes << Array.wrap(translate('create.without_week', { interval: state_change[:interval], frequency: state_change[:frequency], schedule_time: format_time_to_user_time(state_change[:schedule_time]) }))
            if state_change[:frequency] == ::Csat::Constants::MONTHS
              schedule_changes << (state_change[:month_occurrence] ? Array.wrap(translate('create.trigger_on', { month_occurrence: state_change[:month_occurrence] })) : Array.wrap(translate('create.trigger_off', { week_occurrence: state_change[:week_occurrence], day_list: format_day_list(state_change[:day_list]) })))
            end
          end
          if state_change[:end_date]
            schedule_changes << Array.wrap(translate('create.end_date', end_date: format_date_to_user_time_zone(state_change[:end_date])))
          elsif state_change[:ends_after]
            schedule_changes << Array.wrap(translate('create.ends_after', ends_after: state_change[:ends_after]))
          else
            schedule_changes << Array.wrap(translate('create.end_never'))
          end
          schedule_changes << Array.wrap(translate('create.start_date', start_date: format_date_to_user_time_zone(state_change[:start_date])))
        end

        # First events methods

        def process_repeat_survey_event(action, state_change, schedule_changes)
          return unless state_change.any? { |key, _| ::Csat::Constants::REPEAT_SURVEY_EVENT_CONSTANT.include?(key) } || (state_change.key?(:day_list) && state_change[:day_list][1].is_a?(Array))

          old_values, new_values = extract_values_with_keys(state_change, ::Csat::Constants::REPEAT_SURVEY_EVENT_CONSTANT + [:day_list])

          return process_frequency_changes(state_change, schedule_changes, old_values, new_values) if state_change[:frequency]

          schedule_changes << if old_values[:frequency] == ::Csat::Constants::WEEKS
            Array.wrap(translate('update.week_to_week_event', get_optional_keys(old_values, new_values, :week_to_week)))
          else
            Array.wrap(translate('update.day_to_month_event', get_optional_keys(old_values, new_values, :day_to_month)))
          end
        end

        def process_frequency_changes(state_change, schedule_changes, old_values, new_values)
          if month_day?(state_change[:frequency][0]) && state_change[:frequency][1] == ::Csat::Constants::WEEKS
            schedule_changes << Array.wrap(translate('update.day_to_week_event', get_optional_keys(old_values, new_values, :day_to_week)))
          elsif state_change[:frequency][0] == ::Csat::Constants::WEEKS && month_day?(state_change[:frequency][1])
            schedule_changes << Array.wrap(translate('update.week_to_day_event', get_optional_keys(old_values, new_values, :week_to_day)))
          else
            schedule_changes << Array.wrap(translate('update.day_to_month_event', get_optional_keys(old_values, new_values, :day_to_month)))
          end
        end

        # Second event methods

        def process_trigger_on_or_event(action, state_change, schedule_changes)
          return unless state_change.any? { |key, _| ::Csat::Constants::TRIGGER_ON_OR_CONSTANT.include?(key) }

          if state_change.key?(:frequency) # handle one edge case.
            return unless state_change[:frequency][1] == ::Csat::Constants::MONTHS
          end

          old_values, new_values = extract_values_with_keys(state_change, ::Csat::Constants::TRIGGER_ON_OR_CONSTANT + [:day_list])

          if trigger_frequency_change_to_months?(state_change)
            process_frequency_changes_with_months(schedule_changes, new_values)
          elsif transitioning_to_weeks?(old_values, new_values)
            schedule_changes << Array.wrap(translate('update.trigger_on_to_off', { old_month_occurrence: old_values[:month_occurrence], new_week_occurrence: new_values[:week_occurrence], new_day_list: new_values[:day_list] }))
          elsif transitioning_to_months?(old_values, new_values)
            schedule_changes << Array.wrap(translate('update.trigger_off_to_on', { old_week_occurrence: old_values[:week_occurrence], old_day_list: old_values[:day_list], new_month_occurrence: new_values[:month_occurrence] }))
          else
            schedule_changes << (new_values[:month_occurrence] ? Array.wrap(translate('update.trigger_on', { old_month_occurrence: old_values[:month_occurrence], new_month_occurrence: new_values[:month_occurrence] })) :
              Array.wrap(translate('update.trigger_off', { old_week_occurrence: old_values[:week_occurrence], new_week_occurrence: new_values[:week_occurrence], old_day_list: old_values[:day_list], new_day_list: new_values[:day_list] })))
          end
        end

        def process_frequency_changes_with_months(schedule_changes, new_values)
          schedule_changes << (new_values[:month_occurrence] ? Array.wrap(translate('create.trigger_on', { month_occurrence: new_values[:month_occurrence] })) :
                                 Array.wrap(translate('create.trigger_off', { week_occurrence: new_values[:week_occurrence], day_list: new_values[:day_list] })))
        end

        def trigger_frequency_change_to_months?(state_change)
          state_change[:frequency] && state_change[:frequency][1] == ::Csat::Constants::MONTHS
        end

        def transitioning_to_weeks?(old_values, new_values)
          new_values[:week_occurrence] && old_values[:month_occurrence] && new_values[:month_occurrence].nil?
        end

        def transitioning_to_months?(old_values, new_values)
          new_values[:month_occurrence] && old_values[:week_occurrence] && new_values[:week_occurrence].nil?
        end

        # Third event methods

        def process_end_on_after_event(action, state_change, schedule_changes)
          return unless state_change.keys.any? { |key| ::Csat::Constants::END_DATE_AFTER_CONSTANT.include?(key) }
          normalize_end_date(state_change)

          transition_map = {
            transitioning_end_date_to_ends_after?: { template: 'update.end_to_ends_after', args: -> { { end_date: state_change[:end_date][0], ends_after: state_change[:ends_after][1] } } },
            transitioning_ends_after_to_end_date?: { template: 'update.ends_after_to_end', args: -> { { end_date: state_change[:end_date][1], ends_after: state_change[:ends_after][0] } }},
            transitioning_from_end_never_to_ends_after?: { template: 'update.end_never_to_ends_after', args: -> { { ends_after: state_change[:ends_after][1] } } },
            transitioning_from_end_never_to_end_date?: { template: 'update.end_never_to_end_date', args: -> { { end_date: state_change[:end_date][1] } } },
            transitioning_from_ends_after_to_end_never?: { template: 'update.ends_after_to_end_never', args: -> { { ends_after: state_change[:ends_after][0] } } },
            transitioning_end_date_to_end_never?: { template: 'update.end_date_to_end_never', args: -> { { end_date: state_change[:end_date][0] } } }
          }

          transition_map.each do |method, transition|
            schedule_changes << Array.wrap(translate(transition[:template], transition[:args].call)) and return if send(method, state_change)
          end

          handle_default_transition(state_change, schedule_changes)
        end

        def normalize_end_date(state_change)
          return unless state_change.key?(:end_date)

          state_change[:end_date][0] = format_date_to_user_time_zone(state_change[:end_date][0])
          state_change[:end_date][1] = format_date_to_user_time_zone(state_change[:end_date][1])
        end

        def handle_default_transition(state_change, schedule_changes)
          if state_change[:end_date] && state_change[:end_date][1]
            schedule_changes << Array.wrap(translate('update.end_date', { old_end_date: state_change[:end_date][0], new_end_date: state_change[:end_date][1] }))
          else
            schedule_changes << Array.wrap(translate('update.ends_after', { old_ends_after: state_change[:ends_after][0], new_ends_after: state_change[:ends_after][1] }))
          end
        end

        def transitioning_from_end_never_to_ends_after?(state_change)
          state_change.dig(:ends_after, 1) && state_change[:ends_after][0].nil? && !state_change.key?(:end_date)
        end

        def transitioning_from_end_never_to_end_date?(state_change)
          state_change.dig(:end_date, 1) && state_change[:end_date][0].nil? && !state_change.key?(:ends_after)
        end

        def transitioning_from_ends_after_to_end_never?(state_change)
          state_change[:ends_after]&.last.nil? && !state_change.key?(:end_date)
        end

        def transitioning_ends_after_to_end_date?(state_change)
          state_change.dig(:end_date, 1) && state_change[:end_date][0].nil? && state_change[:ends_after]
        end

        def transitioning_end_date_to_ends_after?(state_change)
          state_change[:ends_after]&.last && state_change[:ends_after][0].nil? && state_change.key?(:end_date)
        end

        def transitioning_end_date_to_end_never?(state_change)
          state_change.dig(:end_date, 1).nil? && !state_change.key?(:ends_after)
        end

        # Fourth event method

        def process_start_from_event(action, state_change, schedule_changes)
          return unless state_change.keys.any? { |key| ::Csat::Constants::START_FROM_CONSTANT.include?(key) }

          old_values, new_values = extract_values_with_keys(state_change, ::Csat::Constants::START_FROM_CONSTANT)

          old_values = format_date_to_user_time_zone(old_values[:start_date])
          new_values = format_date_to_user_time_zone(new_values[:start_date])
          return if old_values == new_values

          schedule_changes << Array.wrap(translate('update.start_date', { old_start_date: old_values, new_start_date: new_values}))
        end

        private

        def extract_values_with_keys(state_change, keys)
          old_values = {}
          new_values = {}
          keys.each do |key|
            old_values[key], new_values[key] = if state_change[key]
              [state_change[key][0], state_change[key][1]]
            else
              [properties.dig(:schedule, key), properties.dig(:schedule, key)]
            end
          end
          [old_values, new_values]
        end

        def get_optional_keys(old_values, new_values, event_type)
          event_data = {
            old_interval: old_values[:interval],
            old_frequency: old_values[:frequency],
            old_schedule_time: format_time_to_user_time(old_values[:schedule_time]),
            new_frequency: new_values[:frequency],
            new_interval: new_values[:interval],
            new_schedule_time: format_time_to_user_time(new_values[:schedule_time])
          }
          case event_type
          when :day_to_week
            event_data.merge!(new_day_list: format_day_list(new_values[:day_list]))
          when :week_to_day
            event_data.merge!(old_day_list: format_day_list(old_values[:day_list]))
          when :week_to_week
            event_data.merge!(new_day_list: format_day_list(new_values[:day_list]), old_day_list: format_day_list(old_values[:day_list]))
          end
          event_data
        end

        def properties
          @prop ||= @entry[:content][:properties]
        end

        def format_day_list(day_list)
          day_list.is_a?(Array) ? day_list.join(' ') : day_list
        end

        def month_day?(key)
          %w[months days].include?(key)
        end

        def format_date_to_user_time_zone(date_time_string)
          return unless date_time_string
          formatted_date = date_time_string.in_time_zone(::User.current.time_zone)
          formated_date(formatted_date, { format: :short_day_separated, include_year: true })
        end

        def format_time_to_user_time(time_string)
          user_time_format = ::User.current.time_format
          time_format_str = (user_time_format == '12h') ? ('%I:%M%p') : ('%H:%M')
          time_string.in_time_zone.strftime(time_format_str)
        end
      end
    end
  end
end
