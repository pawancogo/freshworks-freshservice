# frozen_string_literal: true
# This file takes care of transforming the supervisor rule data to the required format.
class SupervisorRuleTransformer < InstanceManagementTransformer
  include Helpdesk::Utils::Attachment
  include InstanceManagement::Modules::Helpers::SupervisorRuleExportHelper

  def transform(result_hash, object, options = {})
    result_hash[:filter_data] = object.filter_data
    transform_conditions(result_hash[:filter_data])
    result_hash[:action_data] = object.action_data
    transform_actions(result_hash[:action_data])
    [result_hash, dependency_hash]
  end

  private

  def transform_conditions(condition_data, nested_rule = false)
    return condition_data if condition_data.blank?
    condition_data.each do |condition|
      condition.deep_symbolize_keys!
      transform_nested_fields(condition, :condition) if condition[:nested_rules].present?
      if condition[:name] == 'hours_since_custom_status'
        condition[:status_id] = transform_status_value(condition[:status_id])
      else
        transform_field_values(condition, :condition)
      end
      should_transform = condition[:field_type].present? || nested_rule
      transform_custom_field_name(condition, :condition, should_transform)
    end
    condition_data
  end

  def transform_actions(action_data, nested_rule = false)
    return action_data if action_data.blank?

    action_data.each do |action|
      action.deep_symbolize_keys!
      transform_nested_fields(action, :action) if action[:nested_rules].present?
      if SPECIAL_ACTION_FIELDS.include?(action[:name])
        transform_special_action(action)
      else
        transform_field_values(action, :action)
        should_transform = action[:field_type].present? || nested_rule
        transform_custom_field_name(action, :action, should_transform)
      end
    end
    action_data
  end

  def transform_special_action(action)
    method_name = "transform_#{action[:name]}"
    send(method_name, action) if respond_to?(method_name, action)
  end

  # Special action transformation methods
  # Transformation of attributes belongs to add task action
  def transform_add_task(action)
    action[:assign_to] = transform_value(:user_id, action[:assign_to])
    action[:workspace_id] = transform_workspace_value(action[:workspace_id]) if action[:workspace_id].present?
    action[:group_belongs] = transform_value(:group_id, action[:group_belongs])
    action[:custom_field] = transform_task_custom_fields(action[:custom_field]) if action[:custom_field].present?
  end

  # Transformation of attributes belongs to add watcher action
  def transform_add_watcher(action)
    action[:value] = transform_value(:agent_id, action[:value])
  end

  # Transformation of attributes belongs to send email to group action
  def transform_send_email_to_group(action)
    action[:email_from] = transform_value(:user_id, action[:email_from]) if action[:email_from].present?
    action[:email_to] = transform_value(:group_id, action[:email_to])
    action[:inline_images] = get_inline_images_data(action[:email_body].to_s)
  end

  # Transformation of attributes belongs to send email to agent action
  def transform_send_email_to_agent(action)
    action[:email_from] = transform_value(:user_id, action[:email_from]) if action[:email_from].present?
    action[:email_to] = transform_value(:user_id, action[:email_to]) if action[:email_to].present?
    action[:inline_images] = get_inline_images_data(action[:email_body].to_s)
  end
  alias :transform_send_email_to_requester :transform_send_email_to_agent

  def transform_add_comment(action)
    action[:inline_images] = get_inline_images_data(action[:comment].to_s)
  end

  def get_inline_images_data(content)
    attachments_meta = get_inline_attachments_meta(content)
    attachments_meta.each_with_object({}) do |meta, out|
      attachment = Account.current.attachments.find_by(id: meta[:attachment_id])
      attachment || next
      out[meta[:url]] = Helpdesk::AttachmentBlueprint.render_as_hash(attachment, view: :inline_export)
    end
  end

  def transform_field_values(data, data_kind)
    return data[:value] if data[:value].blank?

    fetch_attr = fetch_by_attribute(data[:field_type], data_kind)
    data[:value] = transform_value(data[:name], data[:value], fetch_attr)
  end

  def transform_source_value(field_value)
    source_value = Account.current.ticket_sources_from_cache.detect { |source| source.choice_id.to_s.eql?(field_value.to_s) }
    construct_dependency(source_value)
  end

  def transform_status_value(field_value)
    status_value = Account.current.ticket_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
    construct_dependency(status_value)
  end

  def transform_custom_field_name(data, data_kind, should_transform)
    # In several case, name wont be present eg: based_on key alone be present as separate condition data.
    # based_on key represents business hours or not.
    return data[:name] if data[:name].blank? || !should_transform

    data[:name] = transform_field_to_api_name(data[:name], data[:field_type], data_kind)
  end

  def transform_nested_fields(data, data_kind)
    data[:category_name] = transform_field_to_api_name(data[:category_name], data[:field_type], data_kind) if data[:category_name].present?
    case data_kind
    when :condition
      transform_conditions(data[:nested_rules], true)
    when :action
      transform_actions(data[:nested_rules], true)
    else
      nil
    end
  end
end
