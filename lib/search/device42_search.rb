# frozen_string_literal: true
# encoding: utf-8
module Search
  module Device42Search
    include Itam::AuthGateway::Device42Core::Constants

    DEVICE42_COMMON_COLUMNS = [
      :workspace_id, :agent_id, :user_id, :group_id
    ].freeze

    DEVICE42_DEVICE_COLUMNS_ORDER = (
      DEVICE42_COMMON_COLUMNS + [:ci_state, :usage_type, :physical_subtype, :hardware_model]
    ).freeze

    DEVICE42_ASSET_COLUMNS_ORDER = (
      DEVICE42_COMMON_COLUMNS + [:ci_state, :usage_type, :asset_type]
    ).freeze

    DEVICE42_RESOURCE_COLUMNS_ORDER = (
      DEVICE42_COMMON_COLUMNS + [:vendor_resource_type]
    ).freeze

    DEVICE42_SOFTWARE_COMPONENT_COLUMNS_ORDER = (
      [:workspace_id, :type]
    ).freeze

    DEVICE42_BUSINESS_SERVICE_COLUMNS_ORDER = (
      [:workspace_id, :agent_id, :user_id]
    ).freeze

    DEVICE42_APPLICATION_GROUP_COLUMNS_ORDER = (
      [:workspace_id]
    ).freeze

    DEVICE42_APPLICATION_COMPONENT_COLUMNS_ORDER = (
      [:workspace_id]
    ).freeze

    DEVICE42_VIRTUAL_SUBTYPE_OPTIONS = [
      [1, 'Internal VM'],
      [2, 'Amazon EC2 Instance'],
      [3, 'Azure Cloud Service'],
      [4, 'Azure SQL Server'],
      [5, 'Azure Storage'],
      [6, 'Other'],
      [7, 'Outscale Instance'],
      [8, 'Linode Instance'],
      [9, 'DigitalOcean Instance'],
      [10, 'Azure Virtual Machine'],
      [11, 'VMWare'],
      [12, 'Citrix/Xen'],
      [13, 'KVM'],
      [14, 'Hyper-V'],
      [15, 'Docker Container'],
      [16, 'LXC Container'],
      [17, 'Rackspace VM'],
      [18, 'Softlayer VM'],
      [19, 'QEMU'],
      [20, 'Joyent Instance'],
      [21, 'VirtualBox'],
      [22, 'Oracle VM'],
      [23, 'OpenStack'],
      [24, 'Xen'],
      [25, 'LPAR'],
      [26, 'GCE'],
      [27, 'Amazon Service'],
      [28, 'Context'],
      [29, 'Alibaba Cloud Instance'],
      [30, 'Oracle Cloud Instance'],
      [31, 'Kubernetes Container'],
      [32, 'AIX VIOS'],
      [33, 'Nutanix AHV']
    ].freeze

    def device42_show_options(type = 'device')
      columns_order = case type
        when 'device' then DEVICE42_DEVICE_COLUMNS_ORDER
        when 'asset' then DEVICE42_ASSET_COLUMNS_ORDER
        when 'resource' then DEVICE42_RESOURCE_COLUMNS_ORDER
        when 'softwarecomponent' then DEVICE42_SOFTWARE_COMPONENT_COLUMNS_ORDER
        when 'businessservice' then DEVICE42_BUSINESS_SERVICE_COLUMNS_ORDER
        when 'applicationgroup' then DEVICE42_APPLICATION_GROUP_COLUMNS_ORDER
        when 'applicationcomponent' then DEVICE42_APPLICATION_COMPONENT_COLUMNS_ORDER
        else DEVICE42_DEVICE_COLUMNS_ORDER
      end
      columns_order.filter_map { |field| build_field_option(field) }
    end

    def build_field_option(field)
      field_option_builders[field]&.call
    end

    def field_option_builders
      {
        workspace_id: -> { build_workspace_option },
        group_id: -> { build_group_option },
        agent_id: -> { build_agent_option },
        ci_state: -> { build_ci_state_option },
        usage_type: -> { build_usage_type_option },
        user_id: -> { build_user_option },
        vendor_resource_type: -> { build_vendor_resource_type_option },
        type: -> { build_type_option },
        virtual_subtype: -> { build_virtual_subtype_option },
        physical_subtype: -> { build_physical_subtype_option },
        hardware_model: -> { build_hardware_model_option },
        asset_type: -> { build_asset_type_option }
      }
    end

    def build_workspace_option
      {
        condition: :workspace_id,
        name: 'workspace_id',
        container: 'workspace',
        operator: 'eq',
        options: fetch_device42_workspaces,
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Workspace'
      }
    end

    def build_group_option
      {
        condition: :group_id,
        name: 'group_id',
        container: 'multi_select',
        operator: 'eq',
        options: fetch_groups,
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Groups'
      }
    end

    def build_agent_option
      {
        condition: :agent_id,
        name: 'agent_id',
        container: 'multi_select',
        operator: 'eq',
        options: fetch_users,
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Agents'
      }
    end

    def build_ci_state_option
      {
        condition: :ci_state,
        name: 'ci_state',
        container: 'multi_select',
        operator: 'eq',
        options: [['in_use', 'In Use'], ['missing', 'Missing'], ['in_transit', 'In Transit'], ['in_stock', 'In Stock'], ['retired', 'Retired'], ['reserved', 'Reserved'], ['disposed', 'Disposed']],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Asset State'
      }
    end

    def build_usage_type_option
      {
        condition: :usage_type,
        name: 'usage_type',
        container: 'multi_select',
        operator: 'eq',
        options: [%w[permanent Permanent], %w[loaner Loaner]],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Usage Type'
      }
    end

    def build_user_option
      {
        condition: :user_id,
        condition: :user_id,
        container: 'requester',
        operator: 'eq',
        options: fetch_requesters,
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Requesters',
        url: '/search/autocomplete/requesters'
      }
    end

    def build_vendor_resource_type_option
      {
        condition: :vendor_resource_type,
        name: 'vendor_resource_type',
        container: 'text',
        operator: 'eq',
        options: [],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Vendor Resource Type'
      }
    end

    def build_type_option
      {
        condition: :type,
        name: 'type',
        container: 'multi_select',
        operator: 'eq',
        options: [%w[managed Managed], %w[unmanaged Unmanaged], %w[prohibited Prohibited], %w[ignored Ignored]],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Type'
      }
    end

    def build_virtual_subtype_option
      {
        condition: :virtual_subtype,
        name: 'virtual_subtype',
        container: 'multi_select',
        operator: 'eq',
        options: DEVICE42_VIRTUAL_SUBTYPE_OPTIONS,
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Virtual Subtype'
      }
    end

    def build_physical_subtype_option
      physical_subtypes = fetch_physical_subtypes
      {
        condition: :physical_subtype,
        name: 'physical_subtype',
        container: 'multi_select',
        operator: 'eq',
        options: physical_subtypes.presence || [['', 'Loading...']],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Physical Subtype'
      }
    end

    def build_hardware_model_option
      hardware_models = fetch_hardware_models
      {
        condition: :hardware_model,
        name: 'hardware_model',
        container: 'multi_select',
        operator: 'eq',
        options: hardware_models.presence || [['', 'Loading...']],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Hardware'
      }
    end

    def build_asset_type_option
      asset_types = fetch_asset_types
      {
        condition: :asset_type,
        name: 'asset_type',
        container: 'multi_select',
        operator: 'eq',
        options: asset_types.presence || [['', 'Loading...']],
        value: '',
        f_type: :default,
        ff_name: 'default',
        label: 'Asset Type'
      }
    end

    private

    def fetch_device42_workspaces
      workspaces = Workspace.dropdown_choices_by_privilege(:view_ci, false, true)
      workspaces.insert(0, [I18n.t('js_translations.workspace.all_workspaces'), Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, { 'data-logo-url' => AssetHelper.cdn_url('workspace/all-workspaces.svg'), 'data-logo-present' => true, 'data-logo-id' => '' }])
      workspaces
    end

    def fetch_departments
      departments = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: workspace).call
      departments.collect { |dept| [dept.id, CGI.unescapeHTML(dept.name)] }
    end

    def fetch_users
      agents = []
      agents.push([0, I18n.t("helpdesk.tickets.add_watcher.me")])
      current_context = Workspace.bound_identifier(workspace)
      agents.concat(current_context.agents_from_cache.collect { |au| [au.user.id, au.user.name_with_suffix] })
      agents.concat(current_context.deactivated_agents_from_cache.collect { |au| [au.user.id, au.user.deactivated_name] })
      agents.push([-1, I18n.t("filter_options.unassigned") ])
      return agents
    end

    def fetch_requesters
      if @requester_id_param
        requester_id = @requester_id_param.lines.to_a
      elsif @current_options && @current_options.key?("requester_id")
        requester_id = @current_options["requester_id"].split(',')
      end
      @selected_requesters = Account.current.all_users.find(requester_id) if requester_id
      return @selected_requesters || [[1, ""]]
    end

    def fetch_groups
      groups = []
      groups.push([0, I18n.t('filter_options.mygroups') ])
      runtime_scope = (workspace.is_a?(Workspace) && workspace.global_workspace?) ? :account : nil
      all_groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: workspace, runtime_scope: runtime_scope).call
      ws_ids = Account.current.workspaces_from_cache_by_display_ids.keys
      all_groups = all_groups.select { |group| ws_ids.include?(group.workspace_id) }
      groups.concat(all_groups.collect { |g| [g.id, CGI.unescapeHTML(g.name)] })
      groups.push([-1, I18n.t("filter_options.unassigned") ])
      return groups
    end

    def fetch_physical_subtypes
      @physical_subtypes ||= fetch_device42_resource(
        endpoint: ENDPOINTS[:physical_subtypes],
        resource_keys: %w[physical_subtypes data],
        id_keys: %w[physical_subtype_id id pk],
        resource_name: 'physical subtypes'
      )
    end

    def fetch_hardware_models
      @hardware_models ||= fetch_device42_resource(
        endpoint: ENDPOINTS[:hardware_models],
        resource_keys: %w[hardware_models data],
        id_keys: ['hardware_id'],
        resource_name: 'hardware models'
      )
    end

    def fetch_asset_types
      @asset_types ||= fetch_device42_resource(
        endpoint: ENDPOINTS[:asset_types],
        resource_keys: %w[asset_types types data],
        id_keys: ['id'],
        resource_name: 'asset types'
      )
    end

    def fetch_device42_resource(endpoint:, resource_keys:, id_keys:, resource_name:)
      response = perform_device42_request(endpoint)
      return [] unless response.code == 200

      parse_device42_response(response, resource_keys, id_keys, resource_name)
    rescue => e
      Rails.logger.error "Device42: fetch_#{resource_name.tr(' ', '_')} exception - #{e.message}"
      []
    end

    def perform_device42_request(endpoint)
      Itam::AuthGateway::Device42Core::ProxyService.new(
        {},
        endpoint,
        :GET,
        { accessible_workspace_ids: user_privileged_workspaces }
      ).perform
    end

    def parse_device42_response(response, resource_keys, id_keys, resource_name)
      parsed_response = JSON.parse(response.body)
      resources = extract_resource_data(parsed_response, resource_keys)

      return log_and_return_empty(resource_name, 'Unexpected response structure') unless resources.is_a?(Array)

      result = build_resource_options(resources, id_keys)
      Rails.logger.info "Device42: Fetched #{result.size} #{resource_name}"
      result
    end

    def extract_resource_data(parsed_response, resource_keys)
      resource_keys.each do |key|
        return parsed_response[key] if parsed_response[key]
      end
      parsed_response
    end

    def build_resource_options(resources, id_keys)
      resources.collect do |resource|
        id_value = find_value_by_keys(resource, id_keys)
        name_value = resource['name'] || resource['label']
        [id_value.to_s, name_value.to_s]
      end.reject { |id, name| id.blank? || name.blank? }
    end

    def find_value_by_keys(hash, keys)
      keys.each do |key|
        return hash[key] if hash[key]
      end
      nil
    end

    def log_and_return_empty(resource_name, message)
      Rails.logger.warn "Device42: #{message} for #{resource_name}"
      []
    end

    def user_privileged_workspaces(privilege: :view_ci)
      User.current.user_workspace_display_ids_for_privileges(Array(privilege))
    end

    def get_device42_field_label(c_hash)
      c_hash[:label] || c_hash[:name] || 'Unknown Field'
    end

    def workspace
      @curr_workspace || Account.current
    end
  end
end
