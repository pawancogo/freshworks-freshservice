# frozen_string_literal: true

module Asset
  module ServicesTestHelper

    def service_index_pattern(assets, meta_hash, type_fields = false)
      level_fields_mapping = get_level_fields_mapping(assets.map(&:ci_type_id))
      {
        'services' => assets.map { |asset| service_hash(asset, type_fields, { level_fields_mapping: level_fields_mapping }) },
        'meta' => meta_hash
      }.as_json
    end

    def service_show_pattern(asset, type_fields = false)
      level_fields_mapping = get_level_fields_mapping([asset.ci_type_id])
      attachments_hash = {
        'attachments' => attachments_hash(asset.attachments),
        'cloud_files' => cloud_attachments_hash(asset.cloud_files)
      }
      { 'service' => service_hash(asset, type_fields, { level_fields_mapping: level_fields_mapping }).merge(attachments_hash, deleted: asset.deleted) }.as_json
    end

    def service_hash(asset, type_fields, level_field_mappings)
      formatted_asset = {
        id: asset.id,
        display_id: asset.display_id,
        name: asset.name,
        asset_type_id: asset.ci_type_id,
        impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact],
        usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[asset.usage_type],
        author_type: Cmdb::CmdbHelper::AUTHORS_LABEL[asset.author_type],
        description: asset.description,
        asset_tag: asset.asset_tag,
        user_id: asset.user_id,
        department_id: asset.department_id,
        location_id: asset.location_id,
        agent_id: asset.agent_id,
        group_id: asset.group_id,
        assigned_on: asset.assigned_on,
        created_at: asset.created_at,
        updated_at: asset.updated_at,
        department_name: asset.department_name,
        user_name: asset.user_name,
        end_of_life: asset.end_of_life,
        discovery_enabled: asset.is_discovery_enabled,
        created_by_source: asset.author_type,
        created_by_user: ((asset.author_type == 'User') ? asset.author_id : nil),
        last_updated_by_source: asset.last_updated_source,
        last_updated_by_user: ((asset.last_updated_source == 'User') ? asset.last_updated_source_id : nil),
        sources: asset.api_asset_sources
      }
      if type_fields
        type_fields_hash = get_sideloads_json(['type_fields'], asset, level_field_mappings)
        type_fields_hash['type_fields'].tap do |hsh|
          hsh["health_#{Cmdb::CiType.services.id}"] = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[hsh["health_#{Cmdb::CiType.services.id}"]]&.titleize
        end
        formatted_asset.merge!(type_fields_hash)
      end
      formatted_asset.tap { |hsh| hsh[:workspace_id] = asset.workspace_id } if Account.current.multi_workspace_mode?
      formatted_asset
    end

    def search_service_filter_stub(assets_array, service_id, freshquery_stub_params, total_entries, page, per_page = 30)
      allow_any_instance_of(Freshquery::Runner).to receive(:validate_and_transform_es_query).and_return(Freshquery::Response.new(true, "ci_type_id: #{service_id}"))
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([assets_array.last], { total_entries: total_entries, page: page, per_page: per_page }))
    end

    def unstub_search_service_filter
      Search::V2::QueryHandler.any_instance.unstub(:new)
      Freshquery::Runner.any_instance.unstub(:validate_and_transform_es_query)
      Search::V2::QueryHandler.any_instance.unstub(:query_results)
    end

    def generate_attachment(type = 'UserDraft')
      attachment = @account.attachments.build(content: fixture_file_upload('/image33kb.jpg', 'image/jpg'), description: Faker::Lorem.characters(number: 10))
      attachment.save
      update_attachment_size(attachment.id, type, attachment.content_file_size)
      attachment
    end
  end
end
