# frozen_string_literal: true
module Task
  class BulkActionsDelegator < BaseDelegator
    attr_reader :group_id, :owner_id, :custom_fields

    validate :validate_agent_group_mapping, if: -> { owner_id.present? || group_id.present? }
    validate :validate_task_custom_fields, if: -> { @dropdown_fields.present? }

    def initialize(params, items, dropdown_fields)
      @items = items
      @dropdown_fields = dropdown_fields
      @custom_fields = params[:custom_fields]
    end

    private

    def validate_task_custom_fields
      custom_dropdown_choices = @dropdown_fields.each_with_object({}) { |f, res|  res[f.name] = f.choices.map { |choice| choice.id } }
      custom_fields.each do |cf_key, cf_value|
        next if cf_value.blank?
        errors.add("#{cf_key}", I18n.t('validation.invalid_value')) if custom_dropdown_choices.key?(cf_key) && !custom_dropdown_choices[cf_key].include?(cf_value)
      end
    end

    def validate_agent_group_mapping
      validate_agent_presence
      validate_group_presence
      errors.add(:agent_group, I18n.t('cmdb.import.errors.agent_group_mismatch')) if group_id.present? && owner_id.present? && Account.current.agent_groups.participant.where(user_id: owner_id, group_id: group_id).blank?
    end

    def validate_agent_presence
      errors.add(:owner_id, I18n.t('itil.change.tasks.invalid_agent')) if owner_id.present? && Account.current.agents_details_from_cache.detect { |x| x.id == owner_id }.blank?
    end

    def validate_group_presence
      errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) if group_id.present? && Account.current.groups_from_cache.detect { |x| x.id == group_id }.blank?
    end
  end
end
