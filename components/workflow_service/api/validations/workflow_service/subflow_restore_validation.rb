# frozen_string_literal: true
module WorkflowService
  class SubflowRestoreValidation < ApiValidation
    include Admin::WorkflowsHelper
    attr_accessor :subflows

    validate :validate_subflow_restore_by_name
    validate :validate_subflow_restore_by_count
    def initialize(subflows)
      @subflows = subflows
    end

    def validate_subflow_restore_by_name
      return if subflows.nil?
      filtered_subflows = subflows.filter_map do |subflow|
        next unless subflow.inactive?
        message = get_restore_error_message(subflow)
        subflow.id if message.present?
      end
      get_restore_validation_message(filtered_subflows)
    end

    def get_restore_validation_message(subflows)
      return unless subflows.any?
      errors.add(:subflow_restore, I18n.t('activerecord.errors.models.workflow/wf_base.attributes.name.already_exist_subflow')) and return if subflows.length == 1
      errors.add(:subflow_restore, I18n.t('activerecord.errors.models.workflow/wf_base.attributes.name.already_exist_multiple_subflow'))
    end

    def validate_subflow_restore_by_count
      return if subflows.blank?
      subflows_count = get_subflows_count_based_on_workspace(subflows.first)
      errors.add(:subflow_restore, I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')) if subflows_count >= Workflow::MAXIMUM_SUBFLOWS_COUNT_PER_WORKSPACE
    end
  end
end
