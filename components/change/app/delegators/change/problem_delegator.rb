# frozen_string_literal: true
module Change
  class ProblemDelegator < BaseDelegator
    attr_accessor :problem_id, :problem_ids, :problem

    validate :validate_item_ids, on: :associate
    validate :problem_presence, on: :destroy
    validate :check_associated_problem, if: -> { problem }, on: :destroy

    def initialize(params, record)
      @change = record
      @problem_display_id = params[:problem_display_id]
      @item_ids = params[:item_ids]
    end

    private

    def validate_item_ids
      problem_validator = association_validation(@item_ids)
      problem_error(:item_ids, I18n.t('api_error_messages.change_association.problem.invalid_problems', list: problem_validator.validation_handler.item_ids.join(', '))) and return unless problem_validator.valid?
      permissible_problem_ids = problem_validator.permitted_items.map(&:id)
      problem_mapping_ids = Array(@change.problems_attribute_for_getter)
      valid_problem_ids = permissible_problem_ids - problem_mapping_ids
      problem_error(:item_ids, I18n.t('api_error_messages.change_association.problem.already_associated')) and return if valid_problem_ids.blank?
      self.problem_ids = valid_problem_ids
    end

    def problem_presence
      problem_validator = association_validation(@problem_display_id)
      problem_error(:problem_display_id, I18n.t('api_error_messages.change_association.problem.not_exist')) and return unless problem_validator.valid?
      @problem = problem_validator.permitted_items.first
    end

    def check_associated_problem
      problem_exist = @change.list_problems.find_by(display_id: @problem.display_id)
      problem_error(:problem_display_id, I18n.t('api_error_messages.change_association.problem.not_associated')) and return if problem_exist.blank?
      self.problem_id = @problem.id
    end

    def association_validation(problem_display_ids)
      Itil::MultiAssociationValidation.new(
        items: problem_display_ids,
        item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem],
        item_column: :display_id,
        current_user: User.current
      )
    end

    def problem_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
