# frozen_string_literal: true

class ServiceBot::ChangeApprovalTransformer < Blueprinter::Transformer
  # fields supported in notification template, that may become selective based on user_type
  SELECTIVE_FIELDS = [:priority, :impact, :planned_start_date, :planned_end_date]

  def transform(result_hash, object, options = {})
    fields = options[:options][:notify_to].agent? ? SELECTIVE_FIELDS : requester_fields
    fields.each { |f_name| result_hash[f_name] = field_value(object, f_name) }
    result_hash
  end

  private

  def field_value(object, name)
    case name
    when :priority
      object.priority_hash
    when :impact
      object.impact_hash
    else
      object.safe_send(name)
    end
  end

  def requester_fields
    SELECTIVE_FIELDS & visible_field_types
  end

  # can be moved to change model, based on usage
  def visible_field_types
    Account.current.change_fields_from_cache.each_with_object([]) { |i, arr| arr << i.name.to_sym if i.field_options.dig(:meta, :visible_in_portal) }
  end
end
