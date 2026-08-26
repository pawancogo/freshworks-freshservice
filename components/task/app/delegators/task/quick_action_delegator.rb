# frozen_string_literal: true
module Task
  class QuickActionDelegator < BaseDelegator
    include Task::TaskValidationHelper

    attr_reader :assign, :value, :sub_value

    validate :validate_task_parent
    validate :validate_agent_group, if: -> { errors.blank? && update_agent_group? }
    validate :status_closure_validation, if: -> { errors.blank? && update_status? && @item.completed? }

    def initialize(params, task)
      @assign = params[:assign]
      @value = params[:value]
      @sub_value = params[:sub_value]
      @item = task
    end

    private

    %w(status agent_group).each do |value|
      define_method("update_#{value}?") do
        assign.eql?(value)
      end
    end

    def validate_task_parent
      parent_type = @item.taskable_type.demodulize.downcase
      errors.add(:"closed_#{parent_type}", I18n.t("itil.it_tasks.addition_or_updation_failed_on_closed_#{parent_type}")) if Task::Service::TaskParentService.closed_parent?(@item)
    end

    def validate_agent_group
      validate_required_group_agent
      return if errors.present?
      if value.present? && sub_value.present?
        validate_agent_group_presence
      elsif value.present?
        validate_group_presence
      elsif sub_value.present?
        validate_agent_presence
      end
    end

    def validate_required_group_agent
      errors.add(:group, I18n.t('js_translations.ticket_table_ui.mandatory_group_error')) if value.nil? && task_mandatory_fields(@item).any? { |field| field.name.eql?('group_id') }
      errors.add(:agent, I18n.t('js_translations.ticket_table_ui.mandatory_agent_error')) if sub_value.nil? && task_mandatory_fields(@item).any? { |field| field.name.eql?('owner_id') }
    end

    def validate_agent_presence
      errors.add(:owner_id, I18n.t('itil.change.tasks.invalid_agent')) unless valid_owner_id?(@item, sub_value) && !invalid_bussiness_agent?(@item, sub_value)
    end

    def validate_group_presence
      errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) unless valid_group_id?(@item, value)
    end

    def validate_agent_group_presence
      validate_agent_presence
      validate_group_presence
      errors.add(:agent_group, I18n.t('cmdb.import.errors.agent_group_mismatch')) if invalid_agent_group_combination?(@item)
    end

    def status_closure_validation
      errors.add(:mandatory_fields, I18n.t('closure_rules.ticket_errors.mandatory_fields')) if task_mandatory_fields(@item).any? { |field| field.required_for_closure && @item.safe_send(field.name).nil? }
    end
  end
end
