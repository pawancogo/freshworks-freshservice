# frozen_string_literal: true

module Task
  module Status
    DEFAULT_STATUSES = [
      [:open, 'Open', '1', 'open'],
      [:inprogress, 'In Progress', '2', 'inprogress'],
      [:completed, 'Completed', '3', 'completed'],
      [:blocked, 'Blocked', '4', 'blocked']
    ]

    TASKABLE_MODULES = %i(ticket problem change release)

    PARENT_FORM_CLASS = {
      ticket_task: :ticket,
      problem_task: :problem,
      change_task: :change,
      release_task: :release
    }

    DEFAULT_STATUS_VALUES = DEFAULT_STATUSES.map { |st| st[1] }

    DEFAULT_STATUS_NAME_WITH_ID = Hash[*DEFAULT_STATUSES.map { |st| [st[3], st[2]] }.flatten]
    DEFAULT_STATUS_NAMES_BY_KEY = Hash[DEFAULT_STATUSES.map { |i| [i[2], i[1]] }]
    DEFAULT_STATUSES_TYPE_WITH_ID = Hash[DEFAULT_STATUSES.map { |i| [i[0], i[2].to_i] }]
    DEFAULT_STATUSES_ID_WITH_TYPE = Hash[DEFAULT_STATUSES.map { |i| [i[2].to_i, i[3]] }]

    BLOCKED = DEFAULT_STATUS_NAME_WITH_ID['blocked']
    OPEN = DEFAULT_STATUS_NAME_WITH_ID['open']
    IN_PROGRESS = DEFAULT_STATUS_NAME_WITH_ID['inprogress']
    COMPLETED = DEFAULT_STATUS_NAME_WITH_ID['completed']

    STATUS_FIELD_NAME = 'status'
    ACTIVE_STATUSES_LIMIT = 50
    CHOICE_LENGTH_LIMIT = 50

    MIN_CUSTOM_STATUS_ID = 10

    DEFAULT_CHOICE_OPTIONS = { ola_timer: true, deleted: false }.freeze
    VALID_CHOICE_OPTIONS_KEY = %i(ola_timer deleted)

    ORDER_BY = %w(position asc)

    def self.fetch_status_name_by_key(parent_mod, status_id, account = Account.current)
      status = fetch_statuses(parent_mod, account).dig(status_id)
      status.soft_deleted? ? "#{status.translated_value(true)} (#{I18n.t('agent.status.deleted')})" : status.translated_value(true)
    end

    def self.translate_status_name(parent_mod, status_value, account = Account.current)
      if DEFAULT_STATUS_NAME_WITH_ID.key?(status_value)
        I18n.t(status_value)
      else
        status = fetch_statuses(parent_mod, account).values.find { |choice| choice.value.eql?(status_value) }
        return CustomTranslate.label(status_value) unless status
        status.soft_deleted? ? "#{status.translated_value(true)} (#{I18n.t('agent.status.deleted')})" : status.translated_value(true)
      end
    end

    def self.status_options(parent_mod, account = Account.current)
      fetch_statuses(parent_mod, account).each_with_object([]) { |(st_id, st), result| result << [st_id, st.translated_value(true)] if st.active? }
    end

    def self.safe_handle_statuses(mod, default_values, &block)
      PARENT_FORM_CLASS.value?(mod.to_sym) ? block.call : default_values
    end

    def self.fetch_statuses(parent_mod, account = Account.current)
      account.translated_task_statuses(parent_mod)
    end

    def self.fetch_status_ids(parent_mod, account = Account.current)
      safe_handle_statuses(parent_mod, [OPEN, IN_PROGRESS, COMPLETED].map(&:to_i)) do
        fetch_statuses(parent_mod, account).keys
      end
    end

    def self.fetch_active_status_ids(parent_mod, account = Account.current)
      safe_handle_statuses(parent_mod, [OPEN, IN_PROGRESS, COMPLETED].map(&:to_i)) do
        fetch_statuses(parent_mod, account).each_with_object([]) { |(st_id, st), result| result << st_id if st.active? }
      end
    end

    def self.fetch_active_and_ola_enabled_status_ids(parent_mod, account = Account.current)
      safe_handle_statuses(parent_mod, [OPEN, IN_PROGRESS].map(&:to_i)) do
        fetch_statuses(parent_mod, account).each_with_object([]) { |(st_id, st), result| result << st_id if st.ola_timer_enabled? && st.active? }
      end
    end

    def self.fetch_unresolved_status_ids(parent_mod, account = Account.current)
      fetch_status_ids(parent_mod, account).reject { |st| st == Task::Status::COMPLETED.to_i }
    end

    # Status IDs where OLA timer is stopped (ola_timer: false), per taskable module. Used to exclude
    # "completed/closed" tasks that met OLA from violation-flag updates, respecting custom statuses.
    def self.fetch_ola_timer_stopped_status_ids(parent_mod, account = Account.current)
      safe_handle_statuses(parent_mod, [COMPLETED, BLOCKED].map(&:to_i)) do
        fetch_statuses(parent_mod, account).each_with_object([]) { |(st_id, st), result| result << st_id unless st.ola_timer_enabled? }
      end
    end
  end
end
