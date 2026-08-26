# frozen_string_literal: true

module Itil
  module ItTaskStatusConcern
    extend ActiveSupport::Concern

    include Task::Status
    include Itil::ItTaskStatusChoiceConcern

    included do
      before_validation :process_choices, if: Proc.new { status_field? }
      before_save :validate_active_statuses_count, :validate_statuses_length, if: Proc.new { status_field? }
    end

    def process_choices
      return if @choices.blank?

      st_position = 0

      last_occupied_id = last_identifier(@choices)
      @restored_status_ids = []

      @choices.delete_if do |status|
        @status_to_be_deleted = false

        sanitize_status_value(status)

        next if status_already_restored?(status)

        old_status = status_already_exist?(status, @choices)
        status = restore_soft_deleted_status(status, old_status) if new_status?(status) && old_status

        update_status_position(status, st_position += 1)

        next if status_should_be_soft_deleted?(status)

        # handle upsert of the status
        status.id ||= (last_occupied_id += 1)
        configure_status_defaults(status)

        @status_to_be_deleted
      end
    end

    def validate_active_statuses_count
      no_of_active_statuses = @choices.count { |status| status.active? }
      return if no_of_active_statuses <= ACTIVE_STATUSES_LIMIT
      errors.add(label, 'exceeded_status_count')
    end

    def validate_statuses_length
      return if @choices.detect { |status| status.value&.length&.> CHOICE_LENGTH_LIMIT }.blank?
      errors.add(label, 'exceeded_choice_length')
    end

    def status_field?
      @name == STATUS_FIELD_NAME
    end

    def soft_deleted_choices
      @choices.select { |status| status.soft_deleted? }
    end

    def active_choices
      @choices.select { |status| status.active? }
    end

    private

    def sanitize_status_value(status)
      status.value = Helpdesk::HtmlSanitizer.plain(status.value)
    end

    def status_already_restored?(status)
      status.id&.in?(@restored_status_ids)
    end

    def restore_soft_deleted_status(status, old_status)
      return status unless old_status.soft_deleted?

      old_status.choice_options.merge!(status.choice_options)
      old_status.choice_options['deleted'] = false
      @status_to_be_deleted = true
      @restored_status_ids << old_status.id
      old_status
    end

    def update_status_position(status, position)
      status.position = position
    end

    def status_should_be_soft_deleted?(status)
      !new_status?(status) && !status.active?
    end

    def configure_status_defaults(status)
      validate_default_statuses(status) and return if DEFAULT_STATUS_NAMES_BY_KEY.key?(status.id.to_s)

      status.choice_options ||= {}
      status.choice_options.merge!(DEFAULT_CHOICE_OPTIONS) { |_key, p_val, _c_val| p_val }.slice!(*VALID_CHOICE_OPTIONS_KEY)
      status.editable ||= true
      status.custom ||= true
    end

    def new_status?(status)
      !status.id
    end

    def status_already_exist?(status, statuses)
      active_stats, soft_deleted_stats = find_statuses_by_value(status&.value, statuses)
      active_stats_ct, soft_deleted_stats_ct = active_stats.count, soft_deleted_stats.count

      # handle duplicate soft deleted field
      if active_stats_ct > 0 && soft_deleted_stats_ct > 0
        errors.add(label, 'duplicate_soft_deleted_status')
        throw(:abort)
      end

      soft_deleted_stats.first
    end

    def find_statuses_by_value(value, statuses)
      statuses.select { |st| st.id && st.value == value }.partition(&:active?)
    end

    def last_identifier(choices)
      max_id = choices.max_by { |ch| ch&.id.to_i }&.id.to_i || 0
      (max_id > MIN_CUSTOM_STATUS_ID) ? max_id : MIN_CUSTOM_STATUS_ID
    end

    def validate_default_statuses(status)
      st_options = status.choice_options || {}
      st_options['deleted'] = false
      if [OPEN, IN_PROGRESS].include?(status.id.to_s) # Open || Inprogress
        st_options['ola_timer'] = true
      elsif [COMPLETED, BLOCKED].include?(status.id.to_s)
        st_options['ola_timer'] = false
      end
      status.value = DEFAULT_STATUS_NAMES_BY_KEY[status.id.to_s] # restore default value for other languages

      true
    end
  end
end
