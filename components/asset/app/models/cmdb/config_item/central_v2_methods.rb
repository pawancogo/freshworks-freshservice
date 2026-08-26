# frozen_string_literal: true
class Cmdb::ConfigItem
  module CentralV2Methods
    extend ActiveSupport::Concern

    DEFAULT_CONSTANT_MAPPING = {
      aws_region_name: ::Itil::AwsConstants::REGION_NAMES_BY_ID,
      health_name: ::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [k, v.split('_').map(&:capitalize).join(' ')] }.to_h
    }.freeze

    ASSET_FIELD_TO_MODEL_MAP = {
      department_id: 'Itil::Department',
      location_id: 'Cmdb::Location',
      group_id: 'Group',
      agent_id: 'User',
      user_id: 'User',
      ci_type_id: 'Cmdb::CiType',
      depreciation_id: 'Cmdb::Finance::Depreciation',
      product_name: 'Itil::Product',
      vendor_name: 'Itil::Vendor',
      domain_name: 'Itil::Domain',
      asset_state_name: 'Cmdb::CiTypeFieldValues',
      aws_account_name: 'Integrations::CloudService'
    }.freeze

  class_methods do
    def default_type_fields_to_transform
      ::Cmdb::CiTypeField.where(field_type: ::Cmdb::CmdbConstants::ACTIVITY_REPORTS_FIELDS_TYPE_BY_NAME.values).pluck(:name)
    end
  end

    def nullify_deleted_fields_in_analytics
      params = collect_properties_v2.merge(event_uuid: UUIDTools::UUID.timestamp_create.hexdigest)
      central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      central_obj.build_payload(params)
      central_obj.payload[:skip_payload_building] = true
      LoadBalancedSidekiqWorker.enqueue(FreshPipe, {params: central_obj.payload})
    end

    def just_push_to_central
      collect_model_changes_v2
      push_to_central_v2
    end

    def push_to_central_v2(params = collect_properties_v2)
      if event_information
        event_info = params[:event_info]
        event_info[:source_info] = event_information
      end
      super(params)
    end

    def parse_model_changes(_changes)
      return {} unless _changes
      _changes.keys.each do |key|
        case key
        when :name, :asset_tag, :description, :alias_name, :author_type
          _changes[key] = [_changes[key].first, _changes[key].last]
        when :impact, :usage_type
          send("parse_#{key}_name", { key: key, _changes: _changes })
        when :author_id
          name_key = key.to_s.gsub('_id', '_name')
          _changes[key] = [_changes[key].first, _changes[key].last]
          _changes[name_key] = [Enrichment::Constant::DONT_CARE_VALUE, safe_send(name_key)]
        when :department_id, :group_id, :agent_id, :location_id, :user_id, :ci_type_id, :depreciation_id
          parse_default_field_changes(key, _changes)
        when :type_fields
          @default_type_fields_to_transform = Cmdb::ConfigItem.default_type_fields_to_transform
          _changes[key] = _changes[key].each_with_object({}) { |(k, v), hash| hash.merge!(parse_type_field_changes(k, v)) }
        when :workspace_id
          parse_workspace_changes(key, _changes)
        end
      end
      _changes
    end

    def system_changes=(args)
      @central_changes ||= {}
      @central_changes[:system_changes] ||= []
      @central_changes[:system_changes].push(args[:rule])
    end

    {problems: :problems, releases: :releases, changes: :itil_changes}.each do |module_name, association|
      define_method("associated_#{module_name}_count") do
        return 0 if transaction_include_any_action?([:create])
        send(association).visible.select(:id).count
      end
    end

    def associated_tickets_count
      return 0 if transaction_include_any_action?([:create])
      tickets.visible.select(:id).count + ( (usage_type == Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner')) ? associated_loaner_sr_count : 0 )
    end

    def associated_loaner_sr_count
      Helpdesk::Ticket.visible.joins('INNER JOIN catalog_requested_items ON helpdesk_tickets.id = catalog_requested_items.service_request_id AND helpdesk_tickets.account_id = catalog_requested_items.account_id').joins("INNER JOIN cmdb_requests ON cmdb_requests.requestable_id = catalog_requested_items.id AND cmdb_requests.account_id = catalog_requested_items.account_id AND cmdb_requests.requestable_type = 'Catalog::RequestedItem'").where('cmdb_requests.item_type = ? AND cmdb_requests.item_id = ?', Cmdb::Request::ITEM_TYPE[:cmdb_config_item], id).count
    end

    private

    def push_to_central_v2?
      !update_with_empty_changes?
    end

    def update_with_empty_changes?
      return false unless central_v2_operation.eql?(:update)
      return true if @central_changes.blank?
      delete_empty_type_fields if empty_type_fields? # The asset's updated_at will be updated in this case (we are deleting last_audit_date in changes if the changes are within one day for assets with MAC OS (check asset/ci_level_field.rb) ). So pushing to central to ensure analytics accuracy. Hypertrail will not consume as the changes are empty.
      false
    end

    def empty_type_fields?
      @central_changes.key?(:type_fields) && @central_changes[:type_fields].blank?
    end

    def delete_empty_type_fields
      @central_changes.delete(:type_fields)
    end

    def check_model_changes?
      true
    end

    def parse_impact_name(args)
      args[:_changes][:impact_name] = [Cmdb::CmdbHelper::BUSINESS_IMPACT_CHOICES[args[:_changes][args[:key]].first] || Enrichment::Constant::NONE, Cmdb::CmdbHelper::BUSINESS_IMPACT_CHOICES[args[:_changes][args[:key]].last] || Enrichment::Constant::NONE]
    end

    def parse_usage_type_name(args)
      args[:_changes][:usage_type_name] = [Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[args[:_changes][args[:key]].first] || Enrichment::Constant::NONE, Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[args[:_changes][args[:key]].last] || Enrichment::Constant::NONE]
    end

    def parse_default_field_changes(key, _changes)
      records = ASSET_FIELD_TO_MODEL_MAP[key].constantize.where(id: _changes[key], account_id: account.id).index_by(&:id)
      name_key = key.to_s.gsub('_id', '_name')
      _changes[key] = [_changes[key].first, _changes[key].last]
      label_key = key.eql?(:ci_type_id) ? 'label' : 'name'
      _changes[name_key] = [records[_changes[key][0]]&.safe_send(label_key) || Enrichment::Constant::NONE, records[_changes[key][1]]&.safe_send(label_key) || Enrichment::Constant::NONE]
    end

    def parse_type_field_changes(key, value)
      type_field_change = {}
      if key.start_with?('lf_')
        field_record = Account.current.ci_type_fields_from_cache.detect { |f| f.name == key.to_s }
        resolved_values = value.map { |v| fetch_lookup_field_value(field_record, v) }
        type_field_change[key] = [Enrichment::Constant::DONT_CARE_VALUE, resolved_values]
      else
        type_field_change[key] = [Enrichment::Constant::DONT_CARE_VALUE, value]
      end
      return type_field_change unless @default_type_fields_to_transform.include?(key.to_s)
      name_key = key.to_s.split('_')[0..-2].join('_').concat('_name').to_sym
      type_field_change[name_key] = add_additional_type_fields(name_key, value)
      type_field_change
    end

    def add_additional_type_fields(name_key, value)
      return [DEFAULT_CONSTANT_MAPPING.dig(name_key, value[0]) || Enrichment::Constant::NONE, DEFAULT_CONSTANT_MAPPING.dig(name_key, value[1]) || Enrichment::Constant::NONE] if DEFAULT_CONSTANT_MAPPING.key?(name_key)
      if name_key.eql?(:asset_state_name)
        records = ASSET_FIELD_TO_MODEL_MAP[name_key].constantize.where(state_id: value.compact, account_id: account.id).index_by(&:state_id)
      else
        records = ASSET_FIELD_TO_MODEL_MAP[name_key].constantize.where(id: value.compact, account_id: account.id).index_by(&:id)
      end
      [records[value[0]]&.name || Enrichment::Constant::NONE, records[value[1]]&.name || Enrichment::Constant::NONE]
    end

    def parse_workspace_changes(key, _changes)
      workspaces = Account.current.all_ws_from_cache_by_display_id
      name_key = key.to_s.gsub('_id', '_name')
      _changes[key] = [_changes[key].first, _changes[key].last]
      _changes[name_key] = [workspaces[_changes[key][0]]&.name || Enrichment::Constant::NONE, workspaces[_changes[key][1]]&.name || Enrichment::Constant::NONE]
    end
  end
end
