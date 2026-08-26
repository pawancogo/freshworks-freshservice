# frozen_string_literal: true
module BusinessRules::Helper::ServiceRequestExecutorHelper
  include BusinessRules::Helper::RequestedItemFieldHelper

  private

  def conditions_by_eval_on(condition_list)
    split_conds = { service_request: [], current_entity: [], other: [] }
    condition_list.each do |cond|
      eval_on = cond['evaluate_on']

      if %w(service_request current_entity).include?(eval_on)
        cond.delete('evaluate_on')
        split_conds[eval_on.to_sym] << cond
      else
        split_conds[:other] << cond
      end
    end
    split_conds
  end

  def any_cond_list(condition_list, item_id)
    wrapper = service_request_cond_wrapper(item_id)
    split_conds = conditions_by_eval_on(condition_list)

    new_list = []
    id = item_id.to_s

    # add service request conditions
    new_list.concat(
      split_conds[:service_request].map do |cond|
        wrapper.
          merge(evaluate_on: 'service_request').
          merge(subconditions: { id => [cond.symbolize_keys] })
      end
    )

    # add current service request conditions
    new_list.concat(
      split_conds[:current_entity].map do |cond|
        wrapper.
          merge(evaluate_on: 'current_entity').
          merge(subconditions: { id => [cond.symbolize_keys] })
      end
    )

    # add other conditions
    new_list.concat(split_conds[:other].map(&:symbolize_keys))
  end

  def all_cond_list(condition_list, item_id)
    wrapper = service_request_cond_wrapper(item_id)
    split_conds = conditions_by_eval_on(condition_list)

    new_list = []
    id = item_id.to_s

    # add service request conditions
    new_list.concat([
      wrapper.
        merge(evaluate_on: 'service_request').
        merge(subconditions: { id => split_conds[:service_request].map(&:symbolize_keys) })
    ]) if split_conds[:service_request].any?

    # add current service request conditions
    new_list.concat([
      wrapper.
        merge(evaluate_on: 'current_entity').
        merge(subconditions: { id => split_conds[:current_entity].map(&:symbolize_keys) })
    ]) if split_conds[:current_entity].any?

    # add other conditions
    new_list.concat(split_conds[:other].map(&:symbolize_keys))
  end

  def service_request_cond_wrapper(item_id)
    { name: 'requested_catalog_items',
      operator: 'includes_any',
      value: [item_id.to_s] }
  end

  def service_request_business_rules_conditions(rule)
    type, condition_list = rule[:condition].first
    return [type, condition_list] if condition_list.blank?

    resolve_placeholders_for_condition_list(rule[:item_id], condition_list)

    tcl = safe_send("#{type}_cond_list", condition_list, rule[:item_id])
    [type, tcl]
  end

  def resolve_placeholders_for_condition_list(item_id, condition_list)
    condition_list.each do |condition|
      resolve_date_placeholders_for_condition(item_id, condition)
      resolve_attachment_condition_metadata(item_id, condition)
    end
  end

  def resolve_date_placeholders_for_condition(item_id, condition)
    return unless condition.delete('placeholder').eql?('true') && condition['field_type'].eql?('custom_date')

    source_type, field_name = condition['value'].split('.')
    req_item = source_type.eql?('current_entity') ? current_service_request_requested_item : service_request_requested_item(item_id)

    condition['value'].replace(br_condition_date_value.date_value_from_source(req_item, source_type, field_name))
  end

  def resolve_attachment_condition_metadata(item_id, condition)
    return unless condition['field_type'].eql?('no_value')
    return unless %w(is_empty is_not_empty).include?(condition['operator'])
    req_item = if condition['evaluate_on'].eql?('current_entity')
      current_service_request_requested_item
    else
      service_request_requested_item(item_id)
    end
    return if req_item.blank?
    field = requested_item_field(condition['name'], req_item)
    return unless field&.attachment_field?
    # Preserve field name for condition lookup, and pass attachment column for evaluator logic.
    condition['field_type'] = FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE
    condition['column_name'] = field.column_name
  end

  def current_service_request_requested_item
    br_current_entity.requested_catalog_items.detect { |req_item| req_item.id.eql?(current_requested_catalog_item_id) }
  end

  def service_request_requested_item(item_id)
    br_entity.requested_catalog_items.detect { |req_item| req_item.item_id.eql?(item_id) }
  end

  def add_item_id_filter(rule_filter, entity)
    rule_filter.merge!({item_id: entity.requested_catalog_items.map(&:item_id)})
    rule_filter.merge!({workspace_id: entity.workspace_id})
    return rule_filter
  end

  class UserSource
    def self.value_from_contact_fields(user, field_name)
      contact_field = Account.current.contact_form.contact_fields.detect { |contact_field| contact_field.name.eql?(field_name) }
      return unless contact_field
      user.try(contact_field.name)
    end
  end

  class BrRequesterSource < UserSource
    def self.date_value(req_catalog_item, field_name)
      requester = req_catalog_item.service_request.requester
      return unless requester
      value_from_contact_fields(requester, field_name)
    end
  end

  class BrRequestedForSource < UserSource
    def self.date_value(req_catalog_item, field_name)
      req_for_user = req_catalog_item.service_request.service_requested_for ||
        req_catalog_item.service_request.requested_for_user
      return unless req_for_user
      value_from_contact_fields(req_for_user, field_name)
    end
  end

  class BrCurrentUserSource < UserSource
    def self.date_value(req_catalog_item, field_name)
      cur_user = User.current
      return unless cur_user
      value_from_contact_fields(cur_user, field_name)
    end
  end

  class BrServiceRequestSource
    REQ_ITEM_DATE_FIELDS = %w(from_date to_date)

    def self.date_value(req_catalog_item, field_name)
      return req_catalog_item.try(field_name) if REQ_ITEM_DATE_FIELDS.include?(field_name)
      return unless req_catalog_item.safe_send(:custom_field_names).include?(field_name)
      req_catalog_item.custom_field_values[field_name]
    end
  end

  class BrSystemSource
    def self.date_value(req_catalog_item, field_name)
      return Time.zone.now if field_name.eql?('current_date')
    end
  end

  class BrConditionDateValue
    SOURCE_HANDLER = {
      service_request: BrServiceRequestSource,
      current_entity: BrServiceRequestSource,
      requester: BrRequesterSource,
      requested_for: BrRequestedForSource,
      current_user: BrCurrentUserSource,
      system: BrSystemSource
    }

    def date_value_from_source(req_item, src_type, field_name)
      return unless req_item
      strategy = SOURCE_HANDLER[src_type.to_sym]

      dval = strategy.date_value(req_item, field_name)
      return unless dval

      dval.try(:strftime, date_format).to_s
    end

    def date_format
      @_date_format ||= Account.current.date_type(:short_day_separated)
    end
  end

  def br_condition_date_value
    @_br_condition_date_value ||= BrConditionDateValue.new
  end

  def current_requested_catalog_item_id
    value = @params[:requested_item_id] || @params[:id]
    value.to_i
  end

  def br_current_entity
    @current_entity
  end

  def br_entity
    @entity
  end
end
