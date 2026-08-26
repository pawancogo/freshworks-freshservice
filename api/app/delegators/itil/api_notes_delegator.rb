# frozen_string_literal: true
module Itil
  class ApiNotesDelegator < BaseDelegator
    include TimestampFieldsDelegatorConcern

    validate :created_at_check_with_parent_time, if: -> { created_at.present? }
    validate :updated_at_check_with_parent_time, if: -> { updated_at.present? }

    def initialize(note_obj, options)
      @parent = options[:parent]
      super(note_obj)
    end

    def created_at_check_with_parent_time
      errors.add(:created_at, (@parent.is_a?(Itil::Problem) ? :note_created_at_lt_problem_created_at : :note_created_at_lt_change_created_at)) unless valid_timestamp?(@parent.created_at, created_at)
    end

    def updated_at_check_with_parent_time
      errors.add(:updated_at, (@parent.is_a?(Itil::Problem) ? :note_updated_at_lt_problem_created_at : :note_updated_at_lt_change_created_at)) unless valid_timestamp?(@parent.created_at, updated_at)
    end
  end
end
