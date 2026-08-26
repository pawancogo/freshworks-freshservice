# frozen_string_literal: true

require_relative '../base_api_helper'

# Asset ACL (Access Control) Helper
#
# Self-contained role and agent setup for asset / CMDB request specs (HC-2: no
# RolesHelper / UsersHelper). Use for 403 and group-scoped access scenarios.
#
# Also includes CMDB SeedFu seeding (+seed_cmdb_asset_support_data+), v2 JSON headers
# (+v2_json_headers+), thread-local account/workspace restoration (+restore_test_context+;
# requires +@account+ from +before_all+), common status assertions (+expect_forbidden_response+,
# +expect_bad_request_response+), optional payload builders (require matching +let+s such as
# +services_type+, +hardware_type+, +product+), and +create_asset_via_api+ / +update_asset_via_api+
# (require +headers+ from the including spec).
#
# @example
#   include Integration::Assets::AssetAclHelper
#
#   let(:headers) { v2_json_headers(admin_user) }
#   let(:role) { create_acl_role(@account, privileges: [:manage_tickets, :view_ci], name_prefix: 'ci_reader') }
#   let(:agent) { create_acl_agent(@account, role: role) }
#   let(:group_agent) { create_group_scoped_agent(@account, role: role, groups: [some_group]) }

module Integration
  module Assets
    module AssetAclHelper
      # Create a custom role with specific privileges.
      #
      # @param account [Account]
      # @param privileges [Array<Symbol, String>]
      # @param name_prefix [String]
      # @return [Role]
      def create_acl_role(account, privileges: [], name_prefix: 'acl_test')
        role = account.roles.new(
          name: "#{name_prefix}_#{SecureRandom.hex(4)}",
          default: false,
          role_type: 2,
          privilege_list: privileges.map(&:to_s)
        )
        role.save!
        role
      end

      # Create a group for ACL testing.
      #
      # @param account [Account] account the group belongs to
      # @param name [String, nil] display name (auto-generated when nil)
      # @return [Group] persisted Group record
      def create_acl_group(account, name: nil)
        account.make_current
        group = Group.new(
          name: name || "acl_group_#{SecureRandom.hex(4)}",
          account: account
        )
        group.save!
        group
      end

      # Create a department for ACL testing.
      #
      # @param account [Account] account the department belongs to
      # @param name [String, nil] display name (auto-generated when nil)
      # @return [Itil::Department] persisted Department record
      def create_acl_department(account, name: nil)
        account.make_current
        dept_name = name || "acl_dept_#{SecureRandom.hex(4)}"
        now = Time.current
        Itil::Department.insert!({
          name: dept_name,
          account_id: account.id,
          created_at: now,
          updated_at: now
        })
        Itil::Department.find_by!(account_id: account.id, name: dept_name)
      end

      # Create an agent with the given role; optional group membership and scope.
      # Used by specs that rely on +UserRole+ + workspace privilege sync (PR #39813 path).
      #
      # @param groups [Array<Group>] Group records (uses +group.id+ for AgentGroup)
      # @param scope [String] +'entire_helpdesk'+ or +'member_groups'+
      # @return [User]
      def create_acl_agent(account, role:, groups: [], scope: 'entire_helpdesk')
        user = create_acl_agent_user(account)
        assign_acl_agent_role!(user, account, role, scope)
        add_acl_agent_to_groups!(user, groups)
        sync_acl_agent_workspace_privileges!(user)
        user.reload
      end

      # When +groups+ is empty: +entire_helpdesk+ scope (can access assets in any group).
      # When +groups+ is present: +member_groups+ scope and membership in those groups.
      #
      # @param groups [Array<Group>]
      # @return [User]
      def create_group_scoped_agent(account, role:, groups: [])
        if groups.present?
          create_acl_agent(account, role: role, groups: groups, scope: 'member_groups')
        else
          create_acl_agent(account, role: role, groups: [], scope: 'entire_helpdesk')
        end
      end

      # Standard v2 API headers for JSON request bodies (+/api/v2/+).
      #
      # Uses +generate_authorization_header+ from +IntegrationTestHelpers+ (included for
      # +type: :request+ specs).
      #
      # @param user [User]
      # @return [Hash{String => String}]
      def v2_json_headers(user)
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(user)
        }
      end

      # Restore +Account.current+ and primary workspace after an API call cleared them.
      #
      # @return [void]
      def restore_test_context
        @account.make_current
        ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
        ws&.make_current
      end

      # Assert v2 access-denied JSON for forbidden responses.
      #
      # @return [void]
      def expect_forbidden_response
        expect(response).to have_http_status(:forbidden)
        json = JSON.parse(response.body)
        expect(json['code']).to eq('access_denied')
      end

      # Assert HTTP 400 for v2 validation error responses.
      #
      # @return [void]
      def expect_bad_request_response
        expect(response).to have_http_status(:bad_request)
      end

      # Seed CI types, type fields, asset states, and config item sources when missing.
      #
      # @return [void]
      def seed_cmdb_asset_support_data
        acc = Account.current
        return unless acc

        seed_cmdb_ci_types_if_missing(acc)
        seed_cmdb_ci_type_fields_if_missing(acc)
        seed_cmdb_asset_states_if_missing(acc)
        seed_config_item_sources_if_missing(acc)
      end

      # @param overrides [Hash] merged into the default +asset+ hash
      # @return [Hash]
      def build_services_asset_payload(overrides = {})
        {
          asset: {
            name: "Services asset #{SecureRandom.hex(4)}",
            asset_type_id: services_type.id,
            asset_tag: 'Test Asset tag',
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset'
          }.merge(overrides)
        }
      end

      # @param overrides [Hash] merged into the default +asset+ hash
      # @return [Hash]
      def build_laptop_asset_payload(overrides = {})
        {
          asset: {
            name: "Laptop asset #{SecureRandom.hex(4)}",
            asset_type_id: laptop_type.id,
            asset_tag: 'Test Asset tag',
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset'
          }.merge(overrides)
        }
      end

      # @param extra [Hash] merged after hardware + computer field maps
      # @return [Hash]
      def build_hardware_type_fields(extra = {})
        laptop_hardware_level_fields.merge(laptop_computer_level_fields).merge(extra)
      end

      # @return [Hash]
      def laptop_hardware_level_fields
        hid = hardware_type.id
        {
          "product_#{hid}" => product.id,
          "cost_#{hid}" => 5000,
          'salvage' => 123,
          'depreciation_id' => depreciation.id,
          "warranty_#{hid}" => 24,
          "acquisition_date_#{hid}" => '2018-07-26T12:25:04+05:30',
          "warranty_expiry_date_#{hid}" => '2018-07-27T12:25:04+05:30',
          "asset_state_#{hid}" => 'In Use',
          "serial_number_#{hid}" => "SN#{SecureRandom.hex(8)}",
          "last_audit_date_#{hid}" => '2014-07-26T12:25:04+05:30'
        }
      end

      # @return [Hash]
      def laptop_computer_level_fields
        cid = computer_type.id
        {
          "os_#{cid}" => 'Test12',
          "os_version_#{cid}" => '12.01',
          "os_service_pack_#{cid}" => 'Test pack',
          "memory_#{cid}" => 1234,
          "disk_space_#{cid}" => 34,
          "cpu_speed_#{cid}" => 24,
          "cpu_core_count_#{cid}" => 1,
          "mac_address_#{cid}" => '1341333',
          "uuid_#{cid}" => '123',
          "hostname_#{cid}" => 'Test host',
          "computer_ip_address_#{cid}" => '123.233132',
          "last_login_by_#{cid}" => 'Test user'
        }
      end

      # POST +/api/v2/assets+; restores context and returns parsed JSON (+parsed_response+).
      #
      # @param payload [Hash]
      # @return [Hash, Array]
      def create_asset_via_api(payload)
        post '/api/v2/assets', params: payload.to_json, headers: headers
        restore_test_context
        parsed_response
      end

      # PUT +/api/v2/assets/:id+; restores context and returns parsed JSON.
      #
      # @param display_id [Integer]
      # @param payload [Hash]
      # @return [Hash, Array]
      def update_asset_via_api(display_id, payload)
        put "/api/v2/assets/#{display_id}", params: payload.to_json, headers: headers
        restore_test_context
        parsed_response
      end

      # Create a config item (asset) assigned to a group and optional department.
      #
      # @param account [Account] account the asset belongs to
      # @param name [String, nil] asset name (auto-generated when nil)
      # @param group [Group] group the asset is assigned to
      # @param department [Itil::Department, nil] optional department
      # @param ci_type [Cmdb::CiType, nil] CI type (defaults to Services by ref_id, else Hardware)
      # @return [Cmdb::ConfigItem] persisted config item
      def create_acl_asset(account, name: nil, group:, department: nil, ci_type: nil)
        account.make_current
        ensure_acl_cmdb_ci_types_seeded(account)
        ensure_asset_source_exists(account)

        ci_type ||= default_acl_ci_type_for_account(account)

        asset = ::Cmdb::ConfigItem.new(
          name: name || "acl_asset_#{SecureRandom.hex(4)}",
          ci_type_id: ci_type.id,
          account: account,
          group_id: group.id,
          department_id: department&.id,
          workspace_id: Workspace.current.try(:display_id) || primary_workspace_display_id(account),
          author_type: 'User',
          author_id: User.current&.id
        )
        asset.save!
        raise "Asset not persisted: #{asset.errors.full_messages}" unless asset.persisted?

        asset
      end

      private

      def seed_cmdb_ci_types_if_missing(acc)
        return if acc.ci_types.exists?(label: 'Hardware')

        filter = Itil::FeatureConstants::FS_FIXTURES.select { |f| f =~ /^850_/ }
        SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, filter)
      end

      def seed_cmdb_ci_type_fields_if_missing(acc)
        hw = acc.ci_types.find_by(label: 'Hardware')
        return if hw.blank? || ::Cmdb::CiTypeField.where(ci_type_id: hw.id).exists?

        ensure_seed_fu_types_hash_for_cmdb_fields
        SeedFu::PopulateSeed.populate(
          Itil::FeatureConstants::FIXTURE_PATHS,
          ['855_cmdb_ci_type_fields.rb']
        )
      end

      def seed_cmdb_asset_states_if_missing(acc)
        state_field = acc.ci_type_fields.find_by(field_type: 'default_asset_state')
        return if state_field.blank? || ::Cmdb::CiTypeFieldValues.where(ci_type_field_id: state_field.id).exists?

        SeedFu::PopulateSeed.populate(
          Itil::FeatureConstants::FIXTURE_PATHS,
          ['874_ci_asset_states.rb']
        )
      end

      def seed_config_item_sources_if_missing(acc)
        return if ::Cmdb::ConfigItemSource.exists?(account_id: acc.id)

        authors = ::Cmdb::CmdbHelper::AUTHORS_LABEL.values
        index = 0
        while index < authors.length
          author = authors[index]
          ::Cmdb::ConfigItemSource.find_or_create_by!(account_id: acc.id, value: author) do |src|
            src.default = 1
            src.position = index + 1
            src.visible = 1
          end
          index += 1
        end
      end

      # 855_cmdb_ci_type_fields.rb calls +types_hash+ defined only when 850 runs in the same SeedFu load;
      # define a matching helper so we can run 855 alone after CI types already exist.
      def ensure_seed_fu_types_hash_for_cmdb_fields
        return if SeedFu::PopulateSeed.respond_to?(:types_hash)

        SeedFu::PopulateSeed.define_singleton_method(:types_hash) do |mapping_arr, account, key = :parent_name|
          parent_type_names = mapping_arr.filter_map do |h|
            next if h[key].nil?

            "#{h[key].to_s.gsub(/\s/, '_').downcase}_#{account.id}"
          end.uniq
          account.ci_types.where(name: parent_type_names).index_by(&:name)
        end
      end

      def create_acl_agent_user(account)
        # :user_agent factory uses Account.current for role_ids / after(:create); request
        # examples often clear thread-local current before this runs.
        account.make_current
        ws = account.workspaces.find_by(primary: true) || account.workspaces.first
        ws&.make_current

        FactoryBot.create(
          :user_agent,
          account: account,
          name: "agent_#{SecureRandom.hex(4)}",
          email: "agent_#{SecureRandom.hex(6)}@test.example",
          active: true,
          api_key_enabled: true
        )
      end

      def assign_acl_agent_role!(user, account, role, scope)
        ws = account.workspaces.find_by(primary: true) || account.workspaces.first
        scope_int = User::SCOPE_MAPPING_BY_TOKEN[scope] || 0
        user.user_roles.destroy_all
        user.user_roles.reload
        user.user_roles.create!(
          role_id: role.id,
          scope: scope_int,
          workspace_id: ws&.display_id
        )
        user.user_roles.reload
      end

      def add_acl_agent_to_groups!(user, groups)
        groups.each do |group|
          group_id = group.respond_to?(:id) ? group.id : group.to_i
          user.agent_groups.find_or_create_by!(group_id: group_id)
        end
      end

      def sync_acl_agent_workspace_privileges!(user)
        user.workspace_privileges.reload.each do |wp|
          wp.populate_privileges_and_scopes
          wp.save!
        end
        user.clear_privileged_workspaces_cache
        user.clear_workspace_privileges_from_cache
      end

      def ensure_acl_cmdb_ci_types_seeded(account)
        return if @_acl_cmdb_ci_types_seeded_for_account_id == account.id

        unless account.ci_types.exists?(label: 'Hardware')
          filter = Itil::FeatureConstants::FS_FIXTURES.select { |f| f =~ /^850_/ }
          SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, filter)
          account.ci_types.reset
        end
        @_acl_cmdb_ci_types_seeded_for_account_id = account.id
      end

      def default_acl_ci_type_for_account(account)
        types = account.ci_types
        services_ref = ::Cmdb::CmdbConstants::CI_TYPES[:services]
        hardware_ref = ::Cmdb::CmdbConstants::CI_TYPES[:hardware]
        types.find_by(ref_id: services_ref) ||
          types.find_by!(ref_id: hardware_ref)
      end

      def ensure_asset_source_exists(account)
        return if @_asset_source_seeded_for_account_id == account.id

        ::Cmdb::ConfigItemSource.find_or_create_by!(
          account_id: account.id,
          value: ::Cmdb::CmdbHelper::USER_AUTHOR
        ) do |src|
          src.choice_id = (::Cmdb::ConfigItemSource.where(account_id: account.id).maximum(:choice_id) || 0) + 1
          src.position = 1
          src.default = false
          src.visible = true
        end
        @_asset_source_seeded_for_account_id = account.id
      end
    end
  end
end
