# frozen_string_literal: true
class Ticket::TicketQuickUpdateDelegator < BaseDelegator
  attr_reader :assign, :value, :sub_value

  validate :validate_status, if: :update_status?
  validate :validate_priority, if: :update_priority?
  validate :validate_agent_group, if: :update_agent_group?
  validate :bulk_assign_agent_group, if: :update_bulk_assign_agent?

  private

  def initialize(params, cname)
    @assign = params[:assign]
    @value = params[:value]
    @sub_value = params[:sub_value]
    @cname = cname
  end

  %w(status priority agent_group bulk_assign_agent).each do |value|
    define_method("update_#{value}?") do
      assign.eql?(value)
    end
  end

  def validate_agent_group
    validate_required_group_agent
    return if errors.present?
    if(value > 0 && sub_value > 0)
      validate_agent_group_presence
    elsif(value > 0 && sub_value == 0)
      validate_group_presence
    elsif(value == 0 && sub_value > 0)
      validate_agent_presence
    end
  end

  def validate_required_group_agent
    return unless value == 0 || sub_value == 0
    required_group_agent
  end

  def validate_status
    status = Account.current.ticket_status_values_from_cache.map(&:status_id).include?(value)
    errors.add(:status, I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.status'))) unless status
  end

  def validate_priority
    priority = ::Ticket::ApiTicketConstants::PRIORITIES.include?(value)
    errors.add(:priority, I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.priority'))) unless priority
  end

  def validate_agent_presence(key: :agent_id)
    agent = Account.current.agents_from_cache.detect { |x| x.user_id == sub_value }
    errors.add(key, I18n.t('itil.change.tasks.invalid_agent')) unless agent
  end

  def validate_group_presence
    group = Account.current.groups_from_cache.detect { |x| x.id == value }
    errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) unless group
  end

  def validate_agent_group_presence(key: :agent_group)
    validate_agent_presence
    validate_group_presence
    mapping_result = Account.current.agent_groups.participant.where(user_id: sub_value, group_id: value).exists?
    errors.add(key, I18n.t('cmdb.import.errors.agent_group_mismatch')) unless mapping_result
  end

  def required_group_agent
    field_type_arr = Account.current.public_send("#{@cname}_fields").where(field_type: %w(default_agent default_group), required: true).pluck(:field_type)
    errors.add(:group, I18n.t('js_translations.ticket_table_ui.mandatory_group_error')) if field_type_arr.include?('default_group') && (value == 0 || value.nil?)
    errors.add(:agent, I18n.t('js_translations.ticket_table_ui.mandatory_agent_error')) if field_type_arr.include?('default_agent') && sub_value == 0
  end

  def bulk_assign_agent_group
    if value && sub_value
      validate_agent_group_presence
    else
      validate_agent_presence
    end
  end
end
