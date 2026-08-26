# frozen_string_literal: true
module Cmdb
  module AssetAssociationsTestHelper
    def default_asset_fields_data_for_agent(assets, cmdb_request_type = nil)
      assets_array = []
      Cmdb::ConfigItem.where(id: assets.map(&:id)).order(Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_ORDER_BY).includes(:user, :location).each do |asset|
        assets_array << get_fields_hash(asset, cmdb_request_type)
      end
      assets_array
    end

    def assets_fields_label(fields)
      default_field_label_mapping = Asset::FieldsWrapper.new.asset_association_fields.each_with_object({}) { |field, hsh| hsh[field[:name]] = field[:label] }
      fields.map do |field|
        if field.key?(:type_field_id)
          type_field = Cmdb::CiTypeField.find_by(id: field[:type_field_id])
          {label: I18n.t( "ci_type_fields.#{type_field[:field_type]}", default: type_field[:label] ), name: type_field[:name], position: field[:position], type_field_id: field[:type_field_id]}
        else
          label = default_field_label_mapping[field[:name]]
          {label: I18n.t(label), name: field[:name], position: field[:position]}
        end
      end
    end

    def assets_list_response_pattern(assets_array, meta_details = {})
      response = {
        assets: assets_array
      }
      response.merge!(meta: {labels: meta_details[:labels], total_count: meta_details[:total_count]}) if meta_details.present?
      response.as_json
    end

    def create_agent_personalised_column_view(module_name, user_id, fields = nil, cmdb_request_type = nil)
      filter_key = Cmdb::AssetAssociationUtil.association_filter_key(module_name, cmdb_request_type)
      FactoryBot.create(:personalised_columns_view, user_id: user_id, account_id: @account.id, filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter], filter_id: Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[filter_key], data_set: { fields: fields })
    end

    def destroy_agent_personalised_column_view(module_name, user_id, cmdb_request_type = nil)
      filter_key = Cmdb::AssetAssociationUtil.association_filter_key(module_name, cmdb_request_type)
      Wf::PersonalisedColumnsView.find_by(user_id: user_id, filter_id: Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[filter_key], filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter])&.destroy
    end

    def type_field_id(field_label)
      Cmdb::CiTypeField.find_by(label: field_label)&.id
    end

    def destroy_test_assets(assets)
      Cmdb::ConfigItem.where(id: assets.map(&:id)).destroy_all
    end

    def destroy_test_ticket(ticket_display_id)
      Helpdesk::Ticket.find_by(display_id: ticket_display_id).destroy
    end

    def clear_agent_request_store_values(module_name, cmdb_request_type = nil)
      key = Cmdb::AssetAssociationConfigFields.agent_personalised_fields_config_key(module_name, cmdb_request_type)
      RequestStore.store.delete(:agent_portal_asset_type_fields)
      RequestStore.store.delete(key)
    end

    def assert_personalise_columns_response(payload, cmdb_request_type = nil)
      assert_response 200
      assert_equal JSON.parse(response.body)['fields'], payload
      filter_key = Cmdb::AssetAssociationUtil.association_filter_key('ticket', cmdb_request_type)
      actual_view = Wf::PersonalisedColumnsView.where(user_id: User.current.id, filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter], filter_id: Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[filter_key])[0]
      assert_not_nil actual_view
      assert_equal actual_view.data_set['fields'], payload
    end

    def assert_assets_to_associate_response(expected_response)
      assert_response 200
      actual_response = parse_response(response.body)
      assert_equal actual_response, expected_response
    end

    def get_fields_hash(asset, cmdb_request_type = nil)
      fields_hash = default_fields(asset)
      Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(cmdb_request_type) ? service_asset_fields(fields_hash, asset) : asset_fields(fields_hash, asset)
      fields_hash['workspace_id'] = asset.workspace_id if Workspace.multi_workspace_mode?
      fields_hash
    end

    def default_fields(asset)
      { 'id' => asset.id, 'display_id' => asset.display_id, 'name' => asset.name, 'ci_type_name' => asset.ci_type_name }
    end

    def service_asset_fields(fields_hash, asset)
      fields_hash.tap do |hsh|
        hsh['impact'] = I18n.t(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact])
        hsh['group_name'] = asset.group_name || '--'
        hsh['agent_name'] = asset.agent_name || '--'
        hsh[@health_field.name] = asset.health
      end
    end

    def asset_fields(fields_hash, asset)
      fields_hash.tap do |hsh|
        hsh['used_by'] = asset.used_by || '--'
        hsh['location_name'] = asset.location_name || '--'
        hsh[@asset_state_field.name] = asset.state_name || '--'
        hsh[@serial_number_field.name] = asset.serial_number || '--'
      end
    end
  end
end
