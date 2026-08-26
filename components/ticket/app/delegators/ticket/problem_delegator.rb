# frozen_string_literal: true

module Ticket
  class ProblemDelegator < BaseDelegator
    attr_accessor :problem
    validate :ticket_type
    validate :problem_presence
    validate :check_associated_problem, if: -> { problem }

    def initialize(record, options)
      @ticket = record
      @problem_display_id = options[:problem_display_id]
      super(record)
    end

    private

    def problem_presence
      problem_validator = Itil::MultiAssociationValidation.new(items: @problem_display_id, item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], item_column: :display_id)
      problem_validator.valid? ? @problem = problem_validator.permitted_items.first : problem_error(:problem_display_id, I18n.t('validation.ticket_association.problem.problem_not_exist'))
    end

    def check_associated_problem
      @associated_problems = @ticket.problems_attribute_for_getter
      problem_error(:problem_display_id, I18n.t('validation.ticket_association.problem.already_associated')) unless @problem.id == @associated_problems || @associated_problems.nil?
    end

    def ticket_type
      problem_error(:ticket_display_id, I18n.t('validation.ticket_association.problem.incident_association')) unless @ticket.incident? || @ticket.alert? || @ticket.major_incident?
    end

    def problem_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
