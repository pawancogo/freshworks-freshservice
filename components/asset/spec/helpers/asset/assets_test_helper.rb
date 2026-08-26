module Asset::AssetsTestHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Cmdb::VendorHelper
  include Catalog::ItemHelper
  include GroupsTestHelper

  ADDITIONAL_FIELDS = [ :roots_ref_id, :author_id , :last_updated_source, :last_updated_source_id, :sources ]

  def map_asset_fields(asset, sideloads, level_fields_mapping)
    (Asset::AssetConstants.select_fields + ADDITIONAL_FIELDS).map do |field|
      value = [:created_at, :updated_at].include?(field) ? format_date_for_api(asset[field]) : asset[field]
      value = asset[:ci_type_id] if [:asset_type_id].include?(field)
      value = asset.api_asset_sources if field == :sources
      [field.to_s, value]
    end.to_h.merge(get_sideloads_json(sideloads, asset, {level_fields_mapping: level_fields_mapping}))
  end

  def asset_index_pattern(expected_asset_array = [], sideloads = [], root_name = 'assets')
    asset_hash = { 'assets' => [] }
    level_fields_mapping = get_level_fields_mapping(expected_asset_array.map(&:ci_type_id)) if expected_asset_array.present?
    expected_asset_array.each do |asset|
      asset_object = map_asset_fields(asset, sideloads, level_fields_mapping)
      asset_object.merge!({ is_cloud_action_supported: asset.cloud? && Cmdb::CmdbConstants::TAKE_ACTION_SUPPORTED_CI_TYPES.include?(asset.ci_type.ref_id) && Cmdb::CmdbHelper::SOURCE_ID_MAPPING_KEYS.include?(asset.author_type) && Account.current.itam_deprecated_cloud_actions? }) if RSpec.current_example.example_group.name.include?('CloudAssetsController')
      asset_hash['assets'] << asset_object
    end
    get_formatted_asset_index_hash(asset_hash, root_name)
  end

  def asset_show_pattern(expected_asset = {}, sideloads = [], private_api = false)
    asset_hash = { 'asset' => {} }
    level_fields_mapping = get_level_fields_mapping([expected_asset.ci_type_id]) if expected_asset.present?
    asset_hash['asset'] = map_asset_fields(expected_asset, sideloads, level_fields_mapping)
    asset_hash = get_formatted_asset_show_hash(asset_hash)
    asset_hash['asset']['attachments'] = attachments_hash(expected_asset.attachments, private_api)
    asset_hash['asset']['cloud_files'] = cloud_attachments_hash(expected_asset.cloud_files, private_api)
    asset_hash
  end

  def component_payload(options = {}, action = :create)
    payload = {
      'component_type': options[:component_type] || 'Processor',
      'component_data': options[:component_data] || [
        {
          'model': 'Xeon(RX) Core(TM) i7-9750H CPU @ 2.60GHz',
          'cpu_speed': '6',
          'manufacturer': 'Intel'
        }
      ]
    }
    payload.delete(:component_type) if action == :update
    payload
  end

  def normalize_signed_attachment_urls!(response_hash)
    return response_hash unless response_hash.dig('asset', 'attachments')

    response_hash['asset']['attachments'].each do |att|
      next unless att['attachment_url'].is_a?(String)

      att['attachment_url'] = att['attachment_url']
        .gsub(/Expires=\d+/, 'Expires=0')
        .gsub(/Signature=[^&]+/, 'Signature=NORMALIZED')
    end
    response_hash
  end

  def attachments_hash(attachments, private_api = true)
    attachments_array = []
    attachments.each do |attachment|
      hash = {
        id: attachment.id,
        name: attachment.content_file_name,
        attachment_url: attachment.attachment_url_for_api,
        content_type: attachment.content_content_type,
        has_access: attachment.accessible?,
        size: attachment.content_file_size,
        created_at: attachment.created_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
        updated_at: attachment.updated_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
        canonical_url: attachment.canonical_url
      }
      hash[:canonical_path] = attachment.attachment_path if private_api
      attachments_array << hash.deep_stringify_keys
    end
    attachments_array
  end

  def cloud_attachments_hash(cloud_attachments, private_api = true)
    attachments_array = []
    cloud_attachments.each do |attachment|
      hash = {
        id: attachment.id,
        created_at: format_date_for_api(attachment.created_at),
        updated_at: format_date_for_api(attachment.updated_at),
        provider: attachment.provider,
        name: attachment.filename,
        url: attachment.attachment_url
      }
      hash[:application_id] = attachment.application_id if private_api
      attachments_array << hash
    end
    attachments_array
  end

  def get_sideloads_json(sideloads, asset, params = {})
    sideloads_hash = {}
    sideloads.each do |sideload|
      if sideload == 'type_fields'
        date_fields = params[:level_fields_mapping][asset.ci_type_id].map { |field_hash| field_hash['name'] if field_hash['field_type']&.include?('_date') }.compact
        sideloads_hash['type_fields'] = asset.level_field_values(params[:level_fields_mapping][asset.ci_type_id])
        date_fields.each do |date_field|
          sideloads_hash['type_fields'][date_field] = format_date_for_api(sideloads_hash['type_fields'][date_field])
        end
      else
        sideloads_hash[sideload] = asset.send(sideload)
      end
    end
    sideloads_hash
  end

  def nested_field_hash(custom_field)
    nested_values = [custom_field.picklist_values.first]
    nested_values[1] = Cmdb::PicklistValue.where({pickable_id: nested_values[0].id, pickable_type: "Cmdb::PicklistValue"}).first
    nested_values[2] = Cmdb::PicklistValue.where({pickable_id: nested_values[1].id, pickable_type: "Cmdb::PicklistValue"}).first
    field_names = [custom_field.name]
    nested_hash = {field_names[0] => nested_values[0].value}
    custom_field.nested_fields.each do |nested_field|
      field_names.push(nested_field.name)
      nested_hash[field_names[nested_field.level - 1]] = nested_values[nested_field.level - 1].value
    end
    { field_values: nested_hash, field_names: field_names }
  end

  def get_level_fields_mapping(ci_type_ids)
    ci_type_ids = Set.new(ci_type_ids)
    Cmdb::CiType.level_fields_mapping(ci_type_ids)
  end

  def format_asset_hash(asset)
    formatted_asset = {
      'id' => asset['id'],
      'display_id' => asset['display_id'],
      'name' => asset['name'],
      'description' => asset['description'],
      'discovery_enabled' => asset['is_discovery_enabled'],
      'asset_type_id' => asset['ci_type_id'],
      'impact' => asset['impact'] ? Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset['impact']] : asset['impact'],
      'author_type' => asset['author_type'] ? Cmdb::CmdbHelper::AUTHORS_LABEL[asset['author_type']] : asset['author_type'],
      'usage_type' => asset['usage_type'] ? Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[asset['usage_type']] : asset['usage_type'],
      'asset_tag' => asset['asset_tag'],
      'user_id' => asset['user_id'],
      'department_id' => asset['department_id'],
      'location_id' => asset['location_id'],
      'agent_id' => asset['agent_id'],
      'group_id' => asset['group_id'],
      'assigned_on' => asset['assigned_on'],
      'created_at' => asset['created_at'],
      'updated_at' => asset['updated_at'],
      'end_of_life' => asset['end_of_life'].nil? ? asset['end_of_life'] : asset['end_of_life'].to_s,
      'discovery_enabled' => asset['is_discovery_enabled'],
      'created_by_source' => asset['author_type'],
      'created_by_user' => ((asset['author_type'] == 'User') ? asset['author_id'] : nil),
      'last_updated_by_source' => asset['last_updated_source'],
      'last_updated_by_user' => ((asset['last_updated_source'] == 'User') ? asset['last_updated_source_id'] : nil),
      'sources' => asset['sources']
    }
		formatted_asset.merge!('workspace_id' => asset['workspace_id']) if Account.current.multi_workspace_mode?
    type_fields_hash = asset['type_fields']
    if !type_fields_hash.nil?
      if asset['roots_ref_id'].present? && asset['roots_ref_id'] == Cmdb::CmdbConstants::CI_TYPES[:hardware]
        type_fields_hash.merge!({'depreciation_id' => asset['depreciation_id'], 'salvage' => asset['salvage']})
        hardware = Cmdb::CiType.hardware
        key = "asset_state_#{hardware.id}"
        type_fields_hash[key] = @asset_states[type_fields_hash[key]]
        key = "domain_#{hardware.id}"
        type_fields_hash[key] = @domain_names[type_fields_hash[key]]
      elsif asset['roots_ref_id'] == Cmdb::CmdbConstants::CI_TYPES[:services]
        type_fields_hash.tap do |hsh|
          hsh["health_#{Cmdb::CiType.services.id}"] = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[asset['type_fields']["health_#{Cmdb::CiType.services.id}"]]&.titleize
        end
      end
      formatted_asset.merge!({'type_fields' => type_fields_hash})
    end
    formatted_asset['source_asset_ids'] = asset['source_asset_ids'] if asset.key?('source_asset_ids')
    formatted_asset
  end

  def cloud_association_fields(asset)
    {
      'ci_type_name' => asset['ci_type_name'],
      'location_name' => asset['location_name'],
      'used_by' => asset['used_by'],
      'department_name' => asset['department_name'],
      'agent_name' => asset['agent_name'],
      'group_name' => asset['group_name'],
    }
  end

  def get_formatted_asset_show_hash(asset_hash)
    new_hash = { 'asset' => {} }
    new_hash['asset'] = format_asset_hash(asset_hash['asset'])
    new_hash
  end

  def load_status_hash(acc)
    ticket_pcr_status = {}
    ticket_pcr_status['Helpdesk::Ticket'] = Helpdesk::TicketStatus.status_names_from_cache(acc).to_h
    ticket_pcr_status['Itil::Problem'] = Itil::Status.status_id_by_key(acc, 'problem')
    ticket_pcr_status['Itil::Change'] = Itil::Status.status_id_by_key(acc, 'change')
    ticket_pcr_status['Itil::Release'] = Itil::Status.status_id_by_key(acc, 'release')
    ticket_pcr_status
  end

  def request_index_pattern(requests_arr, status_hash, private_api = false)
    requests = []
    requests_arr.each do |req|
      requests << request_pattern(req, status_hash, private_api)
    end
    {'requests' => requests}
  end

  def request_pattern(req, status_hash, private_api)
    {
      'id' => req.id,
      'created_at' => private_api ? req.created_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : req.created_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
      'updated_at' => private_api ? req.updated_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : req.updated_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
      'request_type' => req.requestable_type.demodulize,
      'request_id' => req.requestable.human_display_id,
      'request_details' => req.requestable.subject,
      'workspace_id' => req.requestable.workspace_id,
      'request_status' => status_hash[req.requestable_type][req.requestable.status]
    }
  end

  def tpcr_requests_index_pattern(tpcr_requests_arr, tpcr_type, private_api = false)
    tpcr_requests = []
    tpcr_requests_arr.each do |tpcr_request|
      tpcr_requests << send("#{tpcr_type}_request_pattern", tpcr_request, private_api)
    end
    {tpcr_type.pluralize => tpcr_requests, 'meta' => { 'count' => tpcr_requests.length}}
  end

  def ticket_request_pattern(ticket, private_api = false)
    {
      'id' => ticket.id,
      'subject' => ticket.subject,
      'human_display_id' => ticket.human_display_id,
      'requester_id' => ticket.requester.id,
      'requester_name' => ticket.requester.name,
      'created_at' => private_api ? ticket.created_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : ticket.created_at,
      'updated_at' => private_api ? ticket.updated_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : ticket.updated_at,
      'due_by' => private_api ? ticket.due_by.strftime("%Y-%m-%dT%H:%M:%S%:z") : ticket.due_by
    }
  end

  def problem_request_pattern(problem, private_api = false)
    {
      'id' => problem.id,
      'subject' => problem.subject,
      'human_display_id' => problem.human_display_id,
      'requester_id' => problem.requester.id,
      'requester_name' => problem.requester.name,
      'created_at' => private_api ? problem.created_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : problem.created_at,
      'updated_at' => private_api ? problem.updated_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : problem.updated_at,
    }
  end

  def change_request_pattern(change, private_api = false)
    {
      'id' => change.id,
      'subject' => change.subject,
      'human_display_id' => change.human_display_id,
      'requester_id' => change.requester.id,
      'requester_name' => change.requester.name,
      'planned_start_date' => change.planned_start_date,
      'planned_end_date' => change.planned_end_date,
      'updated_at' => private_api ? change.updated_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : change.updated_at,
      'change_type' => change.change_type_name
    }
  end

  def release_request_pattern(release, private_api = false)
    {
      'id' => release.id,
      'subject' => release.subject,
      'human_display_id' => release.human_display_id,
      'requester_id' => release.requester.id,
      'requester_name' => release.requester.name,
      'work_start_date' => private_api ? release.work_start_date.strftime("%Y-%m-%dT%H:%M:%S%:z") : release.work_start_date,
      'work_end_date' => private_api ? release.work_end_date.strftime("%Y-%m-%dT%H:%M:%S%:z") : release.work_end_date,
      'updated_at' => private_api ? release.updated_at.strftime("%Y-%m-%dT%H:%M:%S%:z") : release.updated_at,
      'release_type' => release.rel_type_name
    }
  end

  def get_formatted_asset_index_hash(asset_hash, root_name = 'assets')
    new_hash = { root_name => [] }
    asset_hash['assets'].each do |asset|
      formatted_asset_hash = format_asset_hash(asset)
      formatted_asset_hash.merge!(cloud_association_fields(asset)) if root_name == 'cloud_assets'
      formatted_asset_hash.merge!({ 'is_cloud_action_supported' => asset[:is_cloud_action_supported] }) if RSpec.current_example.example_group.name.include?('CloudAssetsController') && root_name == 'cloud_assets'
      new_hash[root_name] << formatted_asset_hash
    end
    new_hash
  end

  def component_index_pattern(component_array)
    component_list = []
    component_array.each do |component|
      component_list << component_pattern(component)[:component]
    end
    {
      components: component_list
    }
  end

  def component_pattern(component)
    {
      component: {
        id: Integer,
        component_type: Asset::ComponentConstants::COMP_LABEL_BY_ID[component.component_type],
        component_data: component.data_set.values,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
      }
    }
  end

  def asset_contract_index_pattern(contracts_arr)
    contracts = []
    contracts_arr.each do |con|
      contracts << asset_contract_pattern(con)
    end
    {contracts: contracts}
  end

  def asset_contract_pattern(con)
    {
      id: con.display_id,
      contract_id: con.contract_id,
      contract_type: con.type.is_default? ? I18n.t(Contract::ContractConstants::TYPE_KEYS_BY_KEY[con.contract_type]) : con.type.name,
      contract_name: con.name,
      contract_status: I18n.t(Contract::ContractConstants::STATUS_KEYS_BY_KEY[con.status])
    }
  end

  def asset_issues_pattern(asset)
    {
      'issues' => {
        'tickets_count' => asset.unresolved_tickets_count,
        'problems_count' => asset.unresolved_problems_count,
        'changes_count' => asset.unresolved_changes_count,
        'releases_count' => asset.unresolved_releases_count
      }
    }
  end

  def asset_search_pattern(assets, total_count)
    results = { 'results' => [], 'meta' => { }}
    assets.each do |asset|
      results['results'] << { 'id' => asset.id, 'display_id' => asset.display_id, 'name' => asset.name }
    end
    results['meta']['count'] = total_count
    results
  end

  def asset_states_pattern
    expected = {}
    expected['states'] = @account.ci_asset_states.visible.order_by_position.each_with_object([]) do |state, pattern|
      pattern << {
        'id' => state.state_id,
        'name' => Cmdb::CiTypeFieldValues.translate_state_name(state, Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES),
        'default' => state.is_default
      }
    end
    expected
  end

  def build_asset_access_control_items
    stub_access_control
    @view_ci_role = create_role({ name: 'view_ci_role', privilege_list: [:view_ci] })
    @manage_ci_role = create_role({ name: 'manage_ci_role', privilege_list: [:view_ci, :manage_ci] })
    @delete_ci_role = create_role({ name: 'delete_ci_role', privilege_list: [:view_ci, :manage_ci, :delete_ci] })
    @privileged_group = create_group(@account, {name: 'Asset View Group'})
    @unprivileged_group = create_group(@account, {name: 'Asset Edit Group'})
    @member_group = create_group(@account, {name: 'Asset Member Group'})
    @groups = [@privileged_group.id, @unprivileged_group.id, @member_group.id]
    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@privileged_group.id, @unprivileged_group.id], roles: [{role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @view_spec_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@privileged_group.id, @unprivileged_group.id], roles: [{role_id: @manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @edit_spec_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@privileged_group.id, @unprivileged_group.id], roles: [{role_id: @delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @delete_spec_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}] } ]
    }
    @view_restricted_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}] } ]
    }
    @edit_restricted_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}] } ]
    }
    @delete_restricted_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}] } ]
    }
    @view_member_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}] } ]
    }
    @edit_member_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}] } ]
    }
    @delete_member_group_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}, {role_id: @manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @edit_spec_member_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}, {role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @view_spec_member_agent = add_test_esm_agent(@account, ws_info)

    ws_info = {
      workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: @groups, roles: [{role_id: @delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}, {role_id: @delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @privileged_group.id}] } ]
    }
    @delete_spec_member_agent = add_test_esm_agent(@account, ws_info)

  ensure
    unstub_access_control
  end

  def execute_in_utc_zone(&block)
    Time.use_zone('UTC', &block)
  end

  def stubbed_asset_search_response(assets, total_entries, page_no = 1, offset = 0)
    Search::Utils.wrap_paginate(assets, page_no, offset, total_entries)
  end

  def unstub_search_v2_query_handler_results
    Search::V2::QueryHandler.any_instance.unstub(:query_results)
  end

  def set_custom_header(login_user, mkp_app_name)
    @request.headers['FS-INTEGRATION-NAME'] = JwtHelper.build_service_jwt(mkp_app_name, login_user.single_access_token)
  end

  def destroy_created_ci_in_tests(assets)
    assets.each { |asset| asset.destroy }
  end

  def multi_status_response_pattern(total_count, failure_hash)
    failed_count = 0
    errors = failure_hash.each_with_object([]) do |(error_code, ids), err|
      error_hash = { 'ids' => ids }
      error_hash.merge!(request_error_pattern(error_code).stringify_keys)
      failed_count += ids.size
      err << error_hash
    end
    {
      'success' => 'partial',
      'total_count' => total_count,
      'success_count' => total_count - failed_count,
      'failed_count' => failed_count,
      'errors' => errors
    }
  end

  def update_attachment_size(id, type = 'UserDraft', size = 20 * 1024 * 1024)
    att = Helpdesk::Attachment.find(id)
    att.attachable_id = nil
    att.attachable_type = type
    att.content_file_size = size
    att.save
  end

  def create_asset_with_activities
    @asset = create_config_item(ci_type_id: @account.ci_types.services.id)
    content = "created the asset <a target='_blank' href='/cmdb/items/#{@asset.display_id}'>#{@asset.display_id}</a>"
    @hypertrail_response = []
    @hypertrail_response << construct_config_item_activity_response(content, nil, Time.zone.now)
  end

  def construct_config_item_activity_response(content, sub_contents, timestamp)
    {
      actor: { id: @agent.id, name: @agent.name },
      content: content,
      sub_contents: sub_contents,
      created_at: timestamp.utc.iso8601
    }
  end

  def meta(total_items, total_pages, current_page)
    {
      'meta' => {
        'total_items' => total_items,
        'total_pages' => total_pages,
        'current_page' => current_page
      }
    }
  end

  def bulk_delete_pattern(asset_ids)
    asset_ids.map do |asset_id|
      {
        "id" => asset_id,
        "http_code" => 204
      }
    end
  end

  def construct_bulk_errors(error_hash)
    error_array = []
    error_hash.each do |error|
      error_array << bulk_error_pattern(error)
    end
    error_array
  end

  def bulk_error_pattern(error)
    {
      "id" => error[:id],
      "http_code" => error[:http_code],
      "error" => {
        "code" => error[:code],
        "field" => error[:field],
        "nested_field" => nil,
        "http_code" => error[:http_code],
        "message" => error[:message]
      }
    }
  end
end
