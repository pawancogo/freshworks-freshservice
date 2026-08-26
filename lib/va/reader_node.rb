# frozen_string_literal: true

module Va::ReaderNode
  require 'hashdiff'
  include Workflow::FunctionalNodesUtil
  include Inherits::Record::ServiceMethods
  include Itil::BusinessObject::Helpers
  include Workflow::RangeQueryHelper
  include Concerns::WorkflowNodeLogging
  include Workflow::Evaluators::Helpers

  RETURN_TYPE_BY_NAME = {
    'ANY' => 1,
    'ALL' => 2
  }

  def eval_reader(node, evaluate_on)
    fetch_reader(node, evaluate_on)
  end

  private

  def fetch_reader(node, evaluate_on)
    RequestStore.store[:retry_lego_calls] = true
    begin
      condition = node.data
      match_type = condition.key?(RuleEngine::NestedCondition::ALL) ? RuleEngine::NestedCondition::ALL : RuleEngine::NestedCondition::ANY
      # return_all_records is true if the reader should return all matching records, false if only the first
      return_all_records = Account.current.er_wf_loop_node? && condition[:return_type].eql?(RETURN_TYPE_BY_NAME['ALL'])
      condition[match_type].each do |query|
        if Account.current.er_wf_sep_observability?
          raise Workflow::Exceptions::Reader::InvalidConfiguration if query[:value].nil?
          query[:value] = CGI.unescapeHTML(query[:value].to_s)
        else
          query[:value] = CGI.unescapeHTML(query[:value])
        end
      end
      lego_records = (condition[:evaluate_type].present? && condition[:evaluate_type].to_sym.in?(CUSTOM_READER_TYPE)) ? safe_send("custom_object_#{condition[:evaluate_type]}", condition, evaluate_on, match_type, return_all_records, node.wf_node) : custom_object(condition, evaluate_on, match_type, return_all_records, node.wf_node)
      lego_records = [lego_records] if lego_records.is_a?(Hash)
      data = build_reader_data(return_all_records, lego_records)
      log_node_execution(node_type: :reader, evaluate_on: evaluate_on, workflow: workflow, wf_node: node.wf_node, event_id: id)
      store_node_context(evaluate_on, :reader, condition[:label_id], node.wf_node.to_s, data)
    rescue Workflow::Exceptions::Reader::InvalidConfiguration => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.info "Reader exited - InvalidConfiguration"
      log_node_error(:reader, evaluate_on, workflow, node.wf_node, event_id: id)
    rescue Workflow::Exceptions::Reader::NotFoundError => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.info "LEGO Error for workflow id #{workflow_id}, error_class: #{e.class.name} module id #{evaluate_on.id}, lego_entity id #{condition[:evaluate_on]}. Message: #{e.message}"
      log_node_error(:reader, evaluate_on, workflow, node.wf_node, event_id: id)
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Reader::UnexpectedError.new("Error at evaluate on reader node | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info "LEGO Error for workflow id #{workflow_id}, module id #{evaluate_on.id}, lego_entity id #{condition[:evaluate_on]}. Message: #{e.message}, Backtrace: #{e.backtrace}"
      log_node_error(:reader, evaluate_on, workflow, node.wf_node, event_id: id)
    end
  ensure
    RequestStore.store.delete(:retry_lego_calls)
  end

  private

  def build_reader_data(return_all_records, lego_records)
    if return_all_records
      Rails.logger.info "Reader result count: #{lego_records.count}"
      {
        Va::Constants::BO_RECORDS => lego_records.present?,
        Va::Constants::OBJECT_RECORDS => lego_records
      }
    else
      reader_data = lego_records&.first
      (reader_data || {}).tap do |hsh|
        hsh[Va::Constants::BO_RECORDS] = reader_data.present?
      end
    end
  end

  def custom_object(condition, evaluate_on, match_type, return_all_records, wf_node)
    @lego_field_hash, field_hash, lego_entity, lego_entity_data = field_hash(condition[:evaluate_on])
    return nil if lego_entity.blank?

    records = if Account.current.er_lego_filtering?
      get_value = ->(cond, sub_level_nil_check) do
        filter = filter_query(cond[match_type], evaluate_on, field_hash, nil, sub_level_nil_check, wf_node)
        change_dropdown_filter_query(cond[match_type], filter, lego_entity_data)
        change_dropdown_filter_query_for_subflow(cond[match_type], filter, lego_entity_data)
        Account.current.features_included?(:loop_blocks) && return_all_records && filter['page_size'] = LOOP_NODE_MAX_RECORD
        fetch_record(lego_entity, filter, cond[:sort_by], cond[:order_by])
      end
      condition_dup = Marshal.load(Marshal.dump(condition))
      result = get_value.call(condition, false)
      result = get_value.call(condition_dup, true) if result.blank?
      result
    else
      filter = filter_query(condition[match_type], evaluate_on, field_hash, nil, true, wf_node)
      Account.current.features_included?(:loop_blocks) && return_all_records && filter['page_size'] = LOOP_NODE_MAX_RECORD
      change_dropdown_filter_query(condition[match_type], filter, lego_entity_data)
      change_dropdown_filter_query_for_subflow(condition[match_type], filter, lego_entity_data)
      fetch_record(lego_entity, filter, condition[:sort_by], condition[:order_by])
    end

    processed = Array(records).map { |rec| field_value(rec, lego_entity_data, field_hash).with_indifferent_access }
    return_all_records ? processed : processed.first
  end

  def custom_object_assets(condition, evaluate_on, match_type, return_all_records, wf_node)
    filter = filter_query(condition[match_type], evaluate_on, asset_field_hash, condition[:evaluate_type], true, wf_node)
    filter, sanitized_filter_condition = sanitize_asset_filter_condition(filter)
    records_query = Account.current.config_items.where(filter).where(sanitized_filter_condition).order(condition[:sort_by] => condition[:order_by])
    if return_all_records
      config_items = records_query.limit(50)
      return [] if config_items.blank?
      config_items.map { |config_item| format_asset_attributes(config_item) }
    else
      config_item = records_query.first
      return nil if config_item.blank?
      format_asset_attributes(config_item)
    end
  end

  def format_asset_attributes(config_item)
    placeholder_attributes = {}.tap { |h| ASSET_PLACEHOLDER_FEILDS.each { |p_k, p_v| h[p_k.to_s] = config_item.safe_send(p_v) } }
    placeholder_attributes['custom_fields'] = config_item.levelfield_values.to_json
    placeholder_attributes['source_account_id'] = config_item.get_source_account_id if config_item.get_source_account_id.present? && Account.current.itam_deprecated_cloud_actions?
    asset_attributes = config_item.attributes.merge!(placeholder_attributes)
    parse_asset_date_attributes(asset_attributes)
    asset_attributes['bo_data_source_type'] = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:asset]
    asset_attributes
  end

  # custom_object_inventory_assets, custom_object_inventory_devices, custom_object_inventory_resources
  # Multi-records is not supported for now in itam entities
  %w(inventory_assets inventory_devices inventory_resources).each do |evaluate_type|
    define_method "custom_object_#{evaluate_type}" do |condition, evaluate_on, match_type, _return_all_records, wf_node|
      filter = filter_query(condition[match_type], evaluate_on, send(:"#{evaluate_type}_field_hash"), condition[:evaluate_type], true, wf_node)
      Va::Reader::ItamReaderEntityService.call(entity_type: evaluate_type, filter_hash: filter, sort_by: condition[:sort_by], sort_order: condition[:order_by])
    end
  end
end
