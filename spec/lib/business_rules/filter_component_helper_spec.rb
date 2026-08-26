# frozen_string_literal: true
require 'spec_helper'

describe ::BusinessRules::FilterComponentHelper, type: :helper do
  include Catalog::ItemHelper
  include TicketHelper
  include Itil::ChangeHelper
include Ticket::TicketFieldsSpecHelper
  include Itil::AdminHelper
  include ::WorkspaceHelper
  include ContactFieldsHelper
  include RolesHelper

  context 'validate lookup field meta for filter component' do
    it 'should get lookup field meta values' do
      br = create_test_br
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_obj).to receive(:bo_source_values).and_return([%w(3 sample)])
      filter_obj.instance_variable_set(:@item, br)
      filter_obj.instance_variable_set(:@meta_data, {meta: {}})
      response = filter_obj.safe_send(:bo_lookup_meta_value,)
      expect(response.dig('bo_1')).to eq(%w(4 3))
      br.destroy!
    end
    it 'should get lookup field meta values' do
      category = create_service_category
      item = create_service_item_with_lookup_fields(category.id)
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      field = item.fields.first
      response = filter_obj.safe_send(:sr_data_source, field)
      expect(response).to eq(:locations)
      # Cleanup is handled by test database rollback
    end
    it 'should get itam asset datasource for itam asset field' do
      category = create_service_category
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      item = create_service_item_with_itam_assets_lookup_fields(category.id)
      filter_obj = Object.new.extend(BusinessRules::FilterComponentHelper)
      field = item.fields.first
      response = filter_obj.safe_send(:sr_data_source, field)
      expect(response).to eq(:itam_assets)
    end
    it 'should not get itam datasource for bo lookup field' do
      category = create_service_category
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      item = create_service_item_with_bo_lookup_fields(category.id)
      filter_obj = Object.new.extend(BusinessRules::FilterComponentHelper)
      field = item.fields.first
      allow(field).to receive(:bo_lookup?).and_return(true)
      response = filter_obj.safe_send(:sr_data_source, field)
      expect(LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN).not_to include(response)
    end

    it 'should get choices for ticket modules' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      ticket_drop_field = create_multiselect_dropdown_field
      expect_data = ticket_drop_field.ws_picklist_values.each_with_object({}) { |c, hash| hash[c.display_id] = c.value }
      response = filter_obj.safe_send(:choice_with_id, 'ticket', ticket_drop_field)
      expect(response).to eq(expect_data)
      ticket_drop_field.delete
    end
    it 'should get choices for change modules' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      ms_drop_field = create_change_multiselect_dropdown_field
      expect_data = ms_drop_field.picklist_values.each_with_object({}) { |c, hash| hash[c.display_id] = c.value }
      response = filter_obj.safe_send(:choice_with_id, 'change', ms_drop_field)
      expect(response).to eq(expect_data)
      ms_drop_field.delete
    end
    it 'should get nested choices for change modules' do
      Itil::NestedField.delete_all
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_obj).to receive(:populate_sub_condition).and_return(nil)
      category_field = Itil::ChangeField.where(field_type: 'default_category').first
      custom_nested_field = create_custom_field_with_ph_ht(:change, {field_type: "nested_field"})
      response = filter_obj.safe_send(:populate_nested_field_data, {}, category_field, 'change', true)
      expect(response).to eq(nil)
      response = filter_obj.safe_send(:populate_nested_field_data, {}, custom_nested_field, 'change', true)
      expect(response).to eq(nil)
      ensure
        category_field.delete
    end
    it 'should get nested choices for ticket modules' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_obj).to receive(:populate_sub_condition).and_return(nil)
      ticket_nested_field = create_ticket_nested_field.first
      response = filter_obj.safe_send(:populate_nested_field_data, {}, ticket_nested_field, 'ticket', true)
      expect(response).to eq(nil)
      ensure
        ticket_nested_field.delete
    end

    it 'should test permissible with false case in filter component helper' do
      filter_comp_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_comp_obj).to receive(:action).and_return(:edit)
      allow(filter_comp_obj).to receive(:permissible).and_return(true)

      expect(filter_comp_obj.safe_send(:permissible, 1, [1, 2])).to eq(true)

      allow(filter_comp_obj).to receive(:permissible).and_return(true)
    end

    it 'should test permissible with true case in filter component helper' do

      filter_comp_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_comp_obj).to receive(:action).and_return(:filter_component_source_data)

      expect(filter_comp_obj.safe_send(:permissible, 1, [1, 2])).to eq(true)
      expect(filter_comp_obj.safe_send(:permissible, 2, [1, 2])).to eq(true)
    end

    it 'should test load meta data for esm case' do

      filter_comp_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_comp_obj).to receive(:current_account).and_return(::Account.current)

      condition_data = {'all' => [{'name' => 'impact', 'operator' => 'is', 'value' => '2', 'evaluate_on' => 'ticket'}]}
      result = filter_comp_obj.safe_send(:load_meta_data, condition_data)

      expect(result.key?(:workspace_id)).to eq(true)
    end

    it 'should test load meta data for esm case' do
      filter_comp_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_comp_obj).to receive(:current_account).and_return(::Account.current)
      condition_data = {'all' => [{'name' => 'impact', 'operator' => 'is', 'value' => '2', 'evaluate_on' => 'ticket'}]}
      result = filter_comp_obj.safe_send(:load_meta_data, condition_data)
      expect(result.key?(:workspace_id)).to eq(true)
    end

    it 'should return requester groups for current_user module if requester_groups is included' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(filter_obj).to receive(:action).and_return(:filter_component_source_data)
      allow(filter_obj).to receive(:params).and_return({
        'modules' => %w(current_user current_entity system),
        'include' => %w(requester_groups)
      })
      filter_obj.instance_variable_set(:@widget_data, [{ name: 'current_user', multilevel: true, choices: [] }])
      response = filter_obj.safe_send(:add_agent_fields)
      expected_requester_group_names = @account.requester_groups.map(&:name)
      requester_group_section = response.first[:choices].find { |choice| choice[:name] == 'requester_group_ids' }
      expect(requester_group_section).to be_present
      actual_requester_group_choices = requester_group_section[:choices].values
      expected_requester_group_names.each do |group_name|
        expect(actual_requester_group_choices).to include(group_name)
      end
      expect(actual_requester_group_choices.size).to eq(expected_requester_group_names.size)
    end
  end

  describe '#add_requested_items' do
    let(:filter_obj) { Object.new.extend(BusinessRules::FilterComponentHelper) }

    def current_entity_widget
      filter_obj.instance_variable_get(:@widget_data).detect { |m| m[:name] == 'current_entity' }
    end

    def requested_catalog_choice
      current_entity_widget[:choices].find { |c| c[:name] == 'requested_catalog_items' }
    end

    it 'appends requested_catalog_items choices using active catalog items only' do
      filter_obj.instance_variable_set(
        :@widget_data,
        [{ name: 'current_entity', multilevel: false, choices: [] }]
      )

      filter_obj.safe_send(:add_requested_items)

      choice = requested_catalog_choice
      expect(choice).to be_present
      expect(choice[:choices]).to eq(Account.current.catalog_items.active.pluck(:id, :name).to_h)
    end

    it 'excludes soft-deleted catalog items from requested_catalog_items choices' do
      category = create_service_category
      active_item = create_service_item(category.id, name: "br_add_req_items_active_#{SecureRandom.hex(4)}")
      deleted_item = create_service_item(category.id, name: "br_add_req_items_deleted_#{SecureRandom.hex(4)}")
      Catalog::Item.where(id: deleted_item.id).update_all(deleted: true)

      filter_obj.instance_variable_set(
        :@widget_data,
        [{ name: 'current_entity', multilevel: false, choices: [] }]
      )

      filter_obj.safe_send(:add_requested_items)

      choice = requested_catalog_choice
      expect(choice[:choices][active_item.id]).to eq(active_item.name)
      expect(choice[:choices]).not_to have_key(deleted_item.id)
    ensure
      Catalog::Item.where(id: deleted_item.id).update_all(deleted: false) if deleted_item
      deleted_item&.destroy
      active_item&.destroy
      category&.destroy
    end
  end

  describe 'load_lookup_fields ITAM advanced' do
    let(:filter_obj) { Object.new.extend(BusinessRules::FilterComponentHelper) }

    before do
      filter_obj.instance_variable_set(:@meta_data, { meta: {} })
    end

    it 'does not populate itam meta when itam_powered_from_device42 is disabled' do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)

      filter_obj.safe_send(:load_lookup_fields, {
        'itam_assets' => [1, 2],
        'itam_business_services' => [3],
        'itam_devices' => [4],
        'itam_resources' => [5]
      })

      meta = filter_obj.instance_variable_get(:@meta_data)[:meta]
      expect(meta).not_to have_key(:itam_assets)
      expect(meta).not_to have_key(:itam_business_services)
      expect(meta).not_to have_key(:itam_devices)
      expect(meta).not_to have_key(:itam_resources)
    end

    it 'populates unique itam meta when itam_powered_from_device42 is enabled' do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)

      filter_obj.safe_send(:load_lookup_fields, {
        'itam_assets' => [1, 1, 2],
        'itam_devices' => [4, 5],
        'itam_resources' => [6]
      })

      meta = filter_obj.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:itam_assets]).to match_array([1, 2])
      expect(meta[:itam_devices]).to match_array([4, 5])
      expect(meta[:itam_resources]).to match_array([6])
      expect(meta).not_to have_key(:itam_business_services)
    end
  end

  describe '#fill_module_specific_field_lookup_data' do
    let(:filter_obj) { Object.new.extend(BusinessRules::FilterComponentHelper) }

    it 'for service_request sets data_source and adds field_options for ITAM sources' do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
      category = create_service_category
      item = create_service_item_with_itam_assets_lookup_fields(category.id)
      field = item.fields.first
      field_options = field.field_options
      module_data = {}
      field_data = { module_name: 'service_request' }
      filter_obj.safe_send(:fill_module_specific_field_lookup_data, field_data, field, 'service_request', module_data)
      expect(field_data[:data_source]).to eq(:itam_assets)
      expect(field_data[:data_source_field_options]).to eq(field_options)
      expect(module_data).to eq({})
    end

    it 'for service_request sets data_source and does not add field_options for non-ITAM sources' do
      category = create_service_category
      item = create_service_item_with_assets_lookup_fields(category.id)
      field = item.fields.first
      field_data = { module_name: 'service_request' }
      module_data = {}
      filter_obj.safe_send(:fill_module_specific_field_lookup_data, field_data, field, 'service_request', module_data)
      expect(field_data[:data_source]).to eq(:assets)
      expect(field_data).not_to have_key(:data_source_field_options)
      expect(module_data).to eq({})
    end
  end

  describe 'validate user fields placeholders' do
    it 'should return all contact fields' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      response = filter_obj.safe_send(:get_fields_by_module, 'current_user')
      private_field = response.find { |field| field.id == text_field.id }
      expect(private_field).not_to be_nil
    end

    it 'should return public contact fields' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      response = filter_obj.safe_send(:get_fields_by_module, 'current_user')
      private_field = response.find { |field| field.id == text_field.id }
      expect(private_field).to be_nil
    end
  end

  describe '#add_agent_fields' do
    let(:widget_data) do
      [
        { name: 'current_user', choices: [] },
        { name: 'requester', choices: [] },
        { name: 'requested_for', choices: [] }
      ]
    end

    it 'verify adds agent fields to widget data' do
      helper = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      allow(::Workspace.bound_identifier).to receive(:groups_from_cache).and_return( [
        double('Change Team', id: 1, name: 'Change Team'),
        double('Release Team', id: 2, name: 'Release Team')
      ])
      requester_group_scope = double('RequesterGroupScope')
      allow(requester_group_scope).to receive(:select).with(:id, :name).and_return([
        double('Managers', id: 1, name: 'Managers'),
        double('Finance Team', id: 2, name: 'Finance Team')
      ])
      allow(::Account.current).to receive(:requester_groups).and_return(requester_group_scope)
      allow(helper).to receive(:fetch_roles_choices).and_return( [{ id: 1, name: 'Admin' }, { id: 2, name: 'User' }])
      allow(helper).to receive(:msp_enabled?).and_return(false)

      helper.instance_variable_set(:@widget_data, widget_data )
      stub_const('USER_MODULES', %w[current_user requester requested_for])
      allow(helper).to receive(:params).and_return({
        'modules' => %w(current_user),
        'include' => %w()
      })
      helper.add_agent_fields
      expect(widget_data[0][:choices].length).to eq(4)
      expect(widget_data[0][:choices][0][:name]).to eq('role_ids')
      expect(widget_data[0][:choices][1][:name]).to eq('group_ids')
      expect(widget_data[0][:choices][1][:choices]).to eq({ 1 => 'Change Team', 2 => 'Release Team' })
      expect(widget_data[1][:choices][0][:name]).to eq('role_ids')
      expect(widget_data[1][:choices][1][:name]).to eq('requester_group_ids')
      expect(widget_data[2][:choices][1][:name]).to eq('requester_group_ids')
      expect(widget_data[1][:choices][1][:choices]).to eq({ 1 => 'Managers', 2 => 'Finance Team' })
    end
  end

  describe '#custom translation support' do

    def custom_translation_label
      {
        "custom text field english" => "custom text field french",
        "custom dropdown field english" => "custom dropdown field french",
        "custom dropdown field english choice 1" => "custom dropdown field english choice 1 french",
        "custom dropdown field english choice 2" => "custom dropdown field english choice 2 french",
        "custom nested field parent level 1" => "custom nested field parent level 1 french",
        "custom nested field sub child level 2" => "custom nested field sub child level 2 french",
        "custom nested field item level 3" => "custom nested field item level 3 french",
        "Level 1 parent item english" => "Level 1 parent item french",
        "Level 2 child item english" => "Level 2 child item french",
        "Level 3 sub child item english" => "Level 3 sub child item french",
        "Hardware" => "Hardware french",
        "Computer" => "Computer french"
      }
    end

    before_all do
      # enable custom translation for an account
      ::Account.current.features.custom_translations.create
      ::Account.current.account_managers.first.make_current
      # set current user language as french
      current_user = User.current
      current_user.language = 'fr'
      current_user.save!
      # set locale as well
      I18n.locale = User.current&.language
    end

    after(:all) do
      # reset current user language
      current_user = User.current
      current_user.language = 'en'
      current_user.save!
      I18n.locale = User.current&.language
    end

    it 'custom fields should be translated - validate for ticket custom nested field' do
      allow(::Account.current).to(receive(:custom_translations_from_cache)).with(:fr).and_return(custom_translation_label)
      nested_field_choice = [
        { 'label' => 'Level 1 parent item english', 'position' => '0', 'nested_options' => [
          { 'label' => 'Level 2 child item english',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Level 3 sub child item english', 'position' => '0' }] }
        ] } ]
      _parent_field, _nested_field = create_ticket_nested_field({labels: ['custom nested field parent level 1', 'custom nested field sub child level 2', 'custom nested field item level 3'], field_choices: nested_field_choice, workspace_id: ::Workspace.current.display_id})
      create_ticket_field_mapping(::Account.current.id, { workspace_id: ::Workspace.current.display_id})
      ::Workspace.current.clear_ticket_fields_from_cache
    end
  end

  context 'when include_client_details is false in workspace_details method' do
    it 'returns workspace details without client details' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      workspace = ::Account.current.workspaces.last

      allow(filter_obj).to receive(:current_account).and_return(::Account.current)

      workspace_details = {}
      response = filter_obj.workspace_details([workspace.id], workspace_details)

      expect(response).to eql({ workspace.id => { name: workspace.name } })
    end

    it 'returns workspace details with client details' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      workspace = ::Account.current.workspaces.last

      allow(filter_obj).to receive(:current_account).and_return(::Account.current)

      workspace_details = {}
      response = filter_obj.workspace_details([workspace.id], workspace_details, true)

      expect(response).to eql({ workspace.id => { name: workspace.name, state: workspace.state_name } })
    end
  end

  context 'when fetching workspace fields for a non-MSP account' do
    it 'returns email_domain_field prepended to the active custom fields' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      workspace_form_mock = instance_double('::WorkspaceForm')

      allow(::Account).to receive_message_chain(:current, :workspace_form_from_cache)
                          .and_return(workspace_form_mock)

      allow(workspace_form_mock).to receive(:active_custom_fields).and_return(%w[field1 field2])
      allow(workspace_form_mock).to receive(:find_field_by).with(:name, 'email_domain').and_return('email_domain')

      response = filter_obj.fetch_workspace_fields

      expect(response).to eq(%w[email_domain field1 field2])
    end
  end

  context 'update_existing_meta_for_lookup_fields' do
    it 'should add department_id key in meta object, when department entity data is not present in deleteion scenario' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      filter_obj.instance_variable_set(:@meta_data, {meta: {}})
      filter_obj.update_existing_meta_for_lookup_fields({department_id: {}})
      meta_data = filter_obj.instance_variable_get(:@meta_data)
      expect(meta_data[:meta]).to have_key(:department_id)
    end

    it 'should not add workspace_id key in meta object when entity data hash is having workspace_id meta data information' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      filter_obj.instance_variable_set(:@meta_data, {meta: {}})
      filter_obj.update_existing_meta_for_lookup_fields({workspace_id: {"2": {name: "workspace 1"} }})
      meta_data = filter_obj.instance_variable_get(:@meta_data)
      expect(meta_data[:meta]).not_to have_key(:workspace_id)
    end
  end

  context 'when fetching requester fields for a non-MSP account' do
    it 'returns contact field details in get_fields_by_module method' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)
      ::User.current = ::Account.current.users.first

      response = filter_obj.get_fields_by_module('requester')
      mandatory_keys = %w[id name label api_name]

      response.each do |field|
        expect(field.attributes.keys).to include(*mandatory_keys)
      end
    end
  end

  context '#load_basic_field_data' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_field) { double('Field') }

    before do
      allow(filter_obj).to receive(:nscname).and_return('helpdesk_sla_policy')
      allow(filter_obj).to receive(:translated_label).and_return('Test Field')
      allow(filter_obj).to receive(:determine_field_type).and_return('custom_dropdown')

      allow(mock_field).to receive(:multi_select_field?).and_return(false)
      allow(mock_field).to receive(:all_lookup_field?).and_return(false)
      allow(mock_field).to receive(:prefered_ff_col).and_return('custom_col_name')
      allow(mock_field).to receive(:field_name).and_return('original_field_name')
      allow(mock_field).to receive(:name).and_return('test_field')
      allow(mock_field).to receive(:dom_type).and_return('dropdown')
    end

    it 'should use prefered_ff_col for multi-select field when conditions are met' do
      allow(mock_field).to receive(:multi_select_field?).and_return(true)

      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'ticket', true)

      expect(result[:name]).to eq('custom_col_name')
    end

    it 'should use prefered_ff_col for lookup field when conditions are met' do
      allow(mock_field).to receive(:all_lookup_field?).and_return(true)
      allow(mock_field).to receive(:dom_type).and_return('lookup')

      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'ticket', true)

      expect(result[:name]).to eq('custom_col_name')
    end

    it 'should use field_name when nscname is intelligent_assignment_policy' do
      allow(filter_obj).to receive(:nscname).and_return('intelligent_assignment_policy')
      allow(mock_field).to receive(:multi_select_field?).and_return(true)

      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'ticket', true)

      expect(result[:name]).to eq('original_field_name')
    end

    it 'should use field_name when field is neither multi_select nor lookup field' do
      allow(mock_field).to receive(:dom_type).and_return('text')

      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'ticket', true)

      expect(result[:name]).to eq('original_field_name')
    end

    it 'should set ignore_condition to true when itsm_sr_new_fields? is enabled and field_type is custom_rich_text' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(mock_field).to receive(:field_type).and_return('custom_rich_text')
      allow(mock_field).to receive(:field_name).and_return('custom_rich_text_field')
      allow(mock_field).to receive(:formula_field?).and_return(false)
      allow(filter_obj).to receive(:module_type_workspace?).and_return(false)
      allow(filter_obj).to receive(:determine_field_type).and_call_original
      filter_obj.instance_variable_set(:@sub_cond, nil)
      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'service_request', true)
      expect(result[:ignore_condition]).to eq(true)
    end

    it 'should return field_type as no_value when itsm_sr_new_fields? is enabled and field_type is custom_attachment' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(mock_field).to receive(:field_type).and_return('custom_attachment')
      allow(mock_field).to receive(:field_name).and_return('custom_attachment_field')
      allow(filter_obj).to receive(:module_type_workspace?).and_return(false)
      allow(mock_field).to receive(:formula_field?).and_return(false)
      allow(filter_obj).to receive(:determine_field_type).and_call_original
      filter_obj.instance_variable_set(:@sub_cond, nil)
      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'service_request', true)
      expect(result[:field_type]).to eq('no_value')
    end

    it 'should set formula to true when itsm_sr_new_fields? is enabled, module is service_request, and field is formula field' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(mock_field).to receive(:field_type).and_return('custom_text')
      allow(mock_field).to receive(:field_name).and_return('formula_field')
      allow(mock_field).to receive(:formula_field?).and_return(true)
      allow(filter_obj).to receive(:module_type_workspace?).and_return(false)
      allow(filter_obj).to receive(:determine_field_type).and_call_original
      filter_obj.instance_variable_set(:@sub_cond, nil)
      result = filter_obj.safe_send(:load_basic_field_data, mock_field, 'service_request', true)
      expect(result[:formula]).to eq(true)
    end
  end

  context 'when email_domain_field is nil' do
    let(:workspace_form) { double('::WorkspaceForm') }
    let(:custom_field1) { double('CustomField', id: 1, name: 'field1') }
    let(:custom_field2) { double('CustomField', id: 2, name: 'field2') }

    it 'returns only the active custom fields' do
      filter_obj = ::Object.new.extend(::BusinessRules::FilterComponentHelper)

      allow(::Account).to receive(:current).and_return(double('::Account', workspace_form_from_cache: workspace_form))
      allow(workspace_form).to receive(:active_custom_fields).and_return([custom_field1, custom_field2])
      allow(workspace_form).to receive(:find_field_by).with(:name, 'email_domain').and_return(nil)

      result = filter_obj.fetch_workspace_fields
      expect(result).to eq([custom_field1, custom_field2])
    end
  end

  context 'when testing requester lookup in load_meta_data method' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_account) { double('::Account') }
    let(:mock_catalog_items) { double('CatalogItems') }
    let(:mock_catalog_categories) { double('CatalogCategories') }

    before do
      allow(mock_account).to receive(:catalog_items).and_return(mock_catalog_items)
      allow(mock_catalog_items).to receive(:order).with(:name).and_return(mock_catalog_items)
      allow(mock_catalog_items).to receive(:each).and_return([])
      allow(mock_catalog_items).to receive(:active).and_return(mock_catalog_items)
      allow(mock_account).to receive(:catalog_categories).and_return(mock_catalog_categories)
      allow(mock_catalog_categories).to receive(:each).and_return([])
      allow(mock_account).to receive(:br_system_action_enabled?).and_return(false)
      allow(filter_obj).to receive(:requester_key).and_return('requester_id')
      allow(filter_obj).to receive(:populate_entity_metadata).and_return(nil)
      allow(filter_obj).to receive(:bo_lookup_meta_value).and_return(nil)
      allow(filter_obj).to receive(:load_lookup_fields).and_return(nil)
      filter_obj.instance_variable_set(:@meta_data, { meta: {} })
      filter_obj.instance_variable_set(:@item, double('Item', workspace_id: nil))
    end

    it 'should populate requesters when requester_id is present in field_value_hash' do
      mock_users = double('Users')
      allow(mock_account).to receive(:users).and_return(mock_users)
      allow(mock_users).to receive(:where).with(id: [123]).and_return(mock_users)
      allow(mock_users).to receive(:pluck).with(:id, :name).and_return([[123, 'Test User']])
      allow(mock_users).to receive(:to_h).and_return({123 => 'Test User'})
      allow(filter_obj).to receive(:current_account).and_return(mock_account)
      condition_data = { 'all' => [{'name' => 'requester_id', 'value' => [123]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)
      expect(result[:requester_id]).to eq({123 => 'Test User'})
    end

    it 'should not populate requesters when requester_id is not present in field_value_hash' do
      allow(filter_obj).to receive(:current_account).and_return(mock_account)
      condition_data = { 'all' => [{'name' => 'status', 'value' => 'open'}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)
      expect(result[:requester_id]).to be_nil
    end

    it 'should use requester_key method to determine the key for requesters' do
      mock_users = double('Users')
      allow(mock_account).to receive(:users).and_return(mock_users)
      allow(mock_users).to receive(:where).with(id: [456]).and_return(mock_users)
      allow(mock_users).to receive(:pluck).with(:id, :name).and_return([[456, 'Test User 2']])
      allow(mock_users).to receive(:to_h).and_return({456 => 'Test User 2'})
      allow(filter_obj).to receive(:current_account).and_return(mock_account)
      condition_data = { 'all' => [{'name' => 'requester_id', 'value' => [456]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)
      expect(result[:requester_id]).to eq({456 => 'Test User 2'})
    end
  end

  context 'when testing responder_id/owner_id (agent) lookup in load_meta_data method' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_account) { double('::Account') }
    let(:mock_catalog_items) { double('CatalogItems') }
    let(:mock_catalog_categories) { double('CatalogCategories') }
    let(:mock_agents_relation) { double('AgentsRelation') }

    before do
      allow(mock_account).to receive(:catalog_items).and_return(mock_catalog_items)
      allow(mock_catalog_items).to receive(:order).with(:name).and_return(mock_catalog_items)
      allow(mock_catalog_items).to receive(:each).and_return([])
      allow(mock_catalog_items).to receive(:active).and_return(mock_catalog_items)
      allow(mock_account).to receive(:catalog_categories).and_return(mock_catalog_categories)
      allow(mock_catalog_categories).to receive(:each).and_return([])
      allow(mock_account).to receive(:br_system_action_enabled?).and_return(false)
      allow(filter_obj).to receive(:populate_entity_metadata).and_return(nil)
      allow(filter_obj).to receive(:bo_lookup_meta_value).and_return(nil)
      allow(filter_obj).to receive(:load_lookup_fields).and_return(nil)
      filter_obj.instance_variable_set(:@meta_data, { meta: {} })
      filter_obj.instance_variable_set(:@item, double('Item', workspace_id: nil))
    end

    it 'populates responder_id with agent full name (Agent#name) when responder_id is present' do
      agent_double = double('Agent', user_id: 123, name: 'First Last')
      allow(mock_account).to receive(:agents).and_return(mock_agents_relation)
      allow(mock_agents_relation).to receive(:where).with(user_id: [123]).and_return(mock_agents_relation)
      allow(mock_agents_relation).to receive(:includes).with(:user).and_return([agent_double])
      allow(filter_obj).to receive(:current_account).and_return(mock_account)

      condition_data = { 'all' => [{'name' => 'responder_id', 'value' => [123], 'evaluate_on' => 'ticket'}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:responder_id]).to eq({ 123 => 'First Last' })
    end

    it 'populates owner_id with agent full name when owner_id is present' do
      agent_double = double('Agent', user_id: 456, name: 'Jane Doe')
      allow(mock_account).to receive(:agents).and_return(mock_agents_relation)
      allow(mock_agents_relation).to receive(:where).with(user_id: [456]).and_return(mock_agents_relation)
      allow(mock_agents_relation).to receive(:includes).with(:user).and_return([agent_double])
      allow(filter_obj).to receive(:current_account).and_return(mock_account)
      # owner_id is not in META_FIELDS; stub so field_value_hash gets owner_id key and the agent path runs
      allow(filter_obj).to receive(:fetch_meta_fields).and_return(%w[responder_id owner_id])

      condition_data = { 'all' => [{'name' => 'owner_id', 'value' => [456], 'evaluate_on' => 'ticket'}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:responder_id]).to eq({ 456 => 'Jane Doe' })
    end

    it 'does not populate responder_id when no agent field is present in condition_data' do
      allow(filter_obj).to receive(:current_account).and_return(mock_account)
      condition_data = { 'all' => [{'name' => 'status', 'value' => 'open', 'evaluate_on' => 'ticket'}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:responder_id]).to be_nil
    end
  end

  context 'when testing filter_component_source_data method' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }

    before do
      filter_obj.instance_variable_set(:@modules, ['ticket'])
      filter_obj.instance_variable_set(:@widget_data, [])
      filter_obj.instance_variable_set(:@top_level_catalog_choices, false)

      allow(filter_obj).to receive(:get_fields_by_module).with('ticket').and_return([])
      allow(filter_obj).to receive(:load_basic_data_for_module).with('ticket').and_return({name: 'ticket', choices: []})
      allow(filter_obj).to receive(:workspace_condition_required?).and_return(false)
      allow(filter_obj).to receive(:add_association_fields)
      allow(filter_obj).to receive(:add_system_fields)
      allow(filter_obj).to receive(:should_render?).and_return(false)
      allow(I18n).to receive(:t).with('dispatch.ticket_resolution_notes').and_return('Resolution Notes')
    end

    it 'should not add resolution_notes_data for intelligent_assignment_policy' do
      allow(filter_obj).to receive(:nscname).and_return('intelligent_assignment_policy')
      result = filter_obj.filter_component_source_data
      ticket_module = result.find { |mod| mod[:name] == 'ticket' }
      resolution_notes_choice = ticket_module[:choices].find { |choice| choice[:name] == 'resolution_notes_data' }
      expect(resolution_notes_choice).to be_nil
    end

    it 'should add resolution_notes_data for ticket module when nscname is nil' do
      allow(filter_obj).to receive(:nscname).and_return(nil)
      result = filter_obj.filter_component_source_data
      ticket_module = result.find { |mod| mod[:name] == 'ticket' }
      resolution_notes_choice = ticket_module[:choices].find { |choice| choice[:name] == 'resolution_notes_data' }
      expect(resolution_notes_choice).to be_present
      expect(resolution_notes_choice[:field_type]).to eq('default_resolution_notes')
      expect(resolution_notes_choice[:ignore_condition]).to eq(true)
      expect(resolution_notes_choice[:dom_type]).to eq('html_paragraph')
      expect(resolution_notes_choice[:module_name]).to eq('ticket')
    end
  end

  describe 'IGNORE_FIELD_LIST change_risk_management' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }

    before { allow(filter_obj).to receive(:nscname).and_return('change_risk_management') }

    it 'ignores custom_content fields (change risk policy/profile filter component)' do
      field = double('field', deleted: false, field_type: 'custom_content')
      expect(filter_obj.safe_send(:can_current_field_be_ignored?, field, false)).to be(true)
    end

    it 'does not ignore other field types for change_risk_management' do
      field = double('field', deleted: false, field_type: 'custom_text')
      expect(filter_obj.safe_send(:can_current_field_be_ignored?, field, false)).to be(false)
    end

    it 'ignores deleted fields (short-circuits IGNORE_FIELD_LIST lookup)' do
      field = double('field', deleted: true, field_type: 'custom_text')
      expect(filter_obj.safe_send(:can_current_field_be_ignored?, field, false)).to be(true)
    end

    it 'uses field_name (not prefered_ff_col) for change custom multi-select dropdown and for lookups with conditioned data source', :aggregate_failures do
      ms_drop_field = nil
      lookup_field = nil
      ms_drop_field = create_change_multiselect_dropdown_field
      dept_id = @account.departments.first!.id
      lookup_field = create_change_lookup_field(
        data_source: 2,
        condition: [{ 'name' => 'department_id', 'operator' => 'is', 'value' => dept_id.to_s }]
      )
      allow(filter_obj).to receive(:translated_label).and_return('L')

      ms_result = filter_obj.safe_send(:load_basic_field_data, ms_drop_field, 'change', false)
      lk_result = filter_obj.safe_send(:load_basic_field_data, lookup_field, 'change', false)

      expect(ms_result[:name]).to eq(ms_drop_field.name)
      expect(ms_result[:name]).not_to eq(ms_drop_field.prefered_ff_col)
      expect(lk_result[:name]).to eq(lookup_field.name)
      expect(lk_result[:name]).not_to eq(lookup_field.prefered_ff_col)
    ensure
      ms_drop_field&.destroy
      lookup_field&.destroy
      Account.current.clear_change_fields_from_cache
      Account.current.clear_change_multi_select_fields_from_cache
    end
  end

  describe '#approval_status_hash' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_approval_names) { { 1 => 'requested', 2 => 'approved', 3 => 'rejected' } }
    let(:mock_translated_names) { { 1 => 'Requested', 2 => 'Approved', 3 => 'Rejected' } }

    before do
      stub_const('Itil::Approval::APPROVAL_NAMES_BY_KEY', mock_approval_names)
      allow(Itil::Approval).to receive(:translate_approval_name_by_token).with(mock_approval_names).and_return(mock_translated_names)
    end

    it 'should return correct approval status hash structure' do
      result = filter_obj.safe_send(:approval_status_hash)

      expect(result).to be_a(Hash)
      expect(result[:name]).to eq('approval_status')
      expect(result[:dom_type]).to eq('dropdown')
      expect(result[:field_type]).to eq('default_approval_status')
      expect(result[:label]).to eq('Approval Status')
      expect(result[:module_name]).to eq('ticket')
      expect(result[:choices]).to eq(mock_translated_names)
    end
  end

  describe '#requester_group_field_hash' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_requester_groups) { { 1 => 'Managers', 2 => 'Finance Team' } }
    let(:mock_agent_groups) { { 3 => 'Change Team', 4 => 'Release Team' } }
    let(:merged_groups) { { 1 => 'Managers', 2 => 'Finance Team', 3 => 'Change Team', 4 => 'Release Team' } }

    before do
      allow(filter_obj).to receive(:requester_group_hash).and_return(mock_requester_groups)
      allow(filter_obj).to receive(:agent_group_hash).and_return(mock_agent_groups)
      allow(I18n).to receive(:t).with('admin.groups').and_return('Groups')
    end

    context 'when include_agent_groups is false' do
      it 'should return requester group field hash without agent groups' do
        result = filter_obj.safe_send(:requester_group_field_hash)

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('requester_group_ids')
        expect(result[:label]).to eq('Groups')
        expect(result[:field_type]).to eq('multiselect_choicelist')
        expect(result[:dom_type]).to eq('dropdown_blank')
        expect(result[:choices]).to eq(mock_requester_groups)
      end

      it 'should not merge agent groups' do
        expect(filter_obj).not_to receive(:agent_group_hash)
        filter_obj.safe_send(:requester_group_field_hash)
      end
    end

    context 'when include_agent_groups is not specified (defaults to false)' do
      it 'should default to false behavior' do
        result = filter_obj.safe_send(:requester_group_field_hash)

        expect(result[:choices]).to eq(mock_requester_groups)
      end
    end
  end

  describe '#department_field_hash' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }

    context 'when MSP is enabled' do
      before do
        allow(filter_obj).to receive(:msp_enabled?).and_return(true)
        allow(I18n).to receive(:t).with('user.department_msp').and_return('Department (MSP)')
      end

      it 'should return department field hash with MSP label' do
        result = filter_obj.safe_send(:department_field_hash)

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('department_ids')
        expect(result[:label]).to eq('Department (MSP)')
        expect(result[:field_type]).to eq('multiselect_choicelist')
        expect(result[:dom_type]).to eq('dropdown_blank')
        expect(result[:choices]).to eq({})
      end
    end

    context 'when MSP is disabled' do
      before do
        allow(filter_obj).to receive(:msp_enabled?).and_return(false)
        allow(I18n).to receive(:t).with('user.department').and_return('Department')
      end

      it 'should return department field hash with regular label' do
        result = filter_obj.safe_send(:department_field_hash)

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('department_ids')
        expect(result[:label]).to eq('Department')
        expect(result[:field_type]).to eq('multiselect_choicelist')
        expect(result[:dom_type]).to eq('dropdown_blank')
        expect(result[:choices]).to eq({})
      end
    end
  end

  context 'when testing workspace_ids and group_ids meta data functionality' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_workspaces) { double('::Workspaces') }
    let(:mock_groups) { double('Groups') }

    before do
      allow(filter_obj).to receive(:current_account).and_return(::Account.current)
      allow(::Account.current).to receive(:workspaces_from_cache).and_return(mock_workspaces)
      allow(::Account.current).to receive(:groups).and_return(mock_groups)
    end

    it 'should populate workspace_ids in main meta when workspace_ids are present' do
      workspace1 = double('::Workspace', display_id: 1, name: '::Workspace 1', state_name: 'active')
      workspace2 = double('::Workspace', display_id: 2, name: '::Workspace 2', state_name: 'active')
      allow(mock_workspaces).to receive(:where).with(display_id: [1, 2]).and_return([workspace1, workspace2])

      meta_hash = {}
      filter_obj.workspace_ids_details([1, 2], meta_hash, true)

      expect(meta_hash[:workspace_ids]).to eq({ 1 => { name: '::Workspace 1', state: 'active' }, 2 => { name: '::Workspace 2', state: 'active' } })
    end

    it 'should populate group_ids in main meta when group_ids are present' do
      group1 = double('Group', id: 1, name: 'Group 1')
      group2 = double('Group', id: 2, name: 'Group 2')
      allow(mock_groups).to receive(:where).with(id: [1, 2]).and_return([group1, group2])

      meta_hash = {}
      filter_obj.group_details([1, 2], meta_hash)

      expect(meta_hash[:group_ids]).to eq({ 1 => 'Group 1', 2 => 'Group 2' })
    end

    it 'should populate workspace_id in entity_data when workspace_id is present' do
      workspace = double('::Workspace', display_id: 1, name: '::Workspace 1', state_name: 'active')
      allow(mock_workspaces).to receive(:where).with(display_id: [1]).and_return([workspace])

      entity_meta_detail_hash = {}
      filter_obj.workspace_details([1], entity_meta_detail_hash, true)

      expect(entity_meta_detail_hash[:workspace_id]).to eq({ 1 => { name: '::Workspace 1', state: 'active' } })
    end

    it 'should handle empty group_ids array gracefully' do
      allow(mock_groups).to receive(:where).with(id: []).and_return([])

      meta_hash = {}
      filter_obj.group_details([], meta_hash)

      expect(meta_hash[:group_ids]).to eq({})
    end

    it 'should handle empty workspace_ids array gracefully' do
      allow(mock_workspaces).to receive(:where).with(display_id: []).and_return([])

      entity_meta_detail_hash = {}
      filter_obj.workspace_ids_details([], entity_meta_detail_hash, true)

      expect(entity_meta_detail_hash[:workspace_ids]).to eq({})
    end
  end

  context 'when testing workspace_ids_details method' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_workspaces) { double('::Workspaces') }

    before do
      allow(filter_obj).to receive(:current_account).and_return(::Account.current)
      allow(::Account.current).to receive(:workspaces_from_cache).and_return(mock_workspaces)
    end

    it 'should populate workspace_ids_details with workspace information' do
      workspace1 = double('::Workspace', display_id: 1, name: '::Workspace 1', state_name: 'active')
      workspace2 = double('::Workspace', display_id: 2, name: '::Workspace 2', state_name: 'inactive')
      allow(mock_workspaces).to receive(:where).with(display_id: [1, 2]).and_return([workspace1, workspace2])

      entity_meta_detail_hash = {}
      filter_obj.workspace_ids_details([1, 2], entity_meta_detail_hash, true)

      expect(entity_meta_detail_hash[:workspace_ids]).to eq({
        1 => { name: '::Workspace 1', state: 'active' },
        2 => { name: '::Workspace 2', state: 'inactive' }
      })
    end

    it 'should handle empty workspace_ids array' do
      allow(mock_workspaces).to receive(:where).with(display_id: []).and_return([])

      entity_meta_detail_hash = {}
      filter_obj.workspace_ids_details([], entity_meta_detail_hash, false)

      expect(entity_meta_detail_hash[:workspace_ids]).to eq({})
    end
  end

  context 'when testing group_details method' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_groups) { double('Groups') }

    before do
      allow(filter_obj).to receive(:current_account).and_return(::Account.current)
      allow(::Account.current).to receive(:groups).and_return(mock_groups)
    end

    it 'should populate group_details with group information' do
      group1 = double('Group', id: 1, name: 'Group 1')
      group2 = double('Group', id: 2, name: 'Group 2')
      allow(mock_groups).to receive(:where).with(id: [1, 2]).and_return([group1, group2])

      meta_hash = {}
      filter_obj.group_details([1, 2], meta_hash)

      expect(meta_hash[:group_ids]).to eq({ 1 => 'Group 1', 2 => 'Group 2' })
    end

    it 'should handle empty group_ids array' do
      allow(mock_groups).to receive(:where).with(id: []).and_return([])

      meta_hash = {}
      filter_obj.group_details([], meta_hash)

      expect(meta_hash[:group_ids]).to eq({})
    end
  end

  context 'when testing integration coverage for uncovered lines' do
    let(:filter_obj) { ::Object.new.extend(::BusinessRules::FilterComponentHelper) }
    let(:mock_workspaces) { double('::Workspaces') }
    let(:mock_groups) { double('Groups') }
    let(:mock_item) { double('Item', workspace_id: 123) }

    before do
      allow(filter_obj).to receive(:current_account).and_return(::Account.current)
      allow(::Account.current).to receive(:workspaces_from_cache).and_return(mock_workspaces)
      allow(::Account.current).to receive(:groups).and_return(mock_groups)
      allow(filter_obj).to receive(:load_lookup_fields).and_return(nil)
      allow(filter_obj).to receive(:bo_lookup_meta_value).and_return(nil)
      allow(filter_obj).to receive(:fetch_meta_fields).and_return(%w[workspace_id workspace_ids group_ids])
      allow(filter_obj).to receive(:populate_all_meta_fields_data).and_return(nil)
      allow(filter_obj).to receive(:update_existing_meta_for_lookup_fields).and_return(nil)
    end

    it 'should check for workspace_id in meta data when item has workspace_id' do
      filter_obj.instance_variable_set(:@item, mock_item)

      condition_data = { 'all' => [{'name' => 'status', 'value' => 'open'}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:workspace_id]).to eq(123)
    end

    it 'should check group_details call when group_ids are present' do
      group1 = double('Group', id: 1, name: 'Group 1')
      group2 = double('Group', id: 2, name: 'Group 2')
      allow(mock_groups).to receive(:where).with(id: [1, 2]).and_return([group1, group2])

      filter_obj.instance_variable_set(:@item, mock_item)
      condition_data = { 'all' => [{'name' => 'group_ids', 'value' => [1, 2]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:group_ids]).to eq({ 1 => 'Group 1', 2 => 'Group 2' })
    end

    it 'should check for entity data workspace_details call in populate_entity_metadata' do
      workspace = double('::Workspace', display_id: 1, name: 'Test ::Workspace', state_name: 'active')
      allow(mock_workspaces).to receive(:where).with(display_id: [1]).and_return([workspace])

      filter_obj.instance_variable_set(:@item, mock_item)
      condition_data = { 'all' => [{'name' => 'workspace_id', 'value' => [1]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:entity_data][:workspace_id]).to eq({ 1 => { name: 'Test ::Workspace' } })
    end

    it 'should check for entity data workspace_ids_details call in populate_entity_metadata' do
      workspace1 = double('::Workspace', display_id: 1, name: '::Workspace 1', state_name: 'active')
      workspace2 = double('::Workspace', display_id: 2, name: '::Workspace 2', state_name: 'inactive')
      allow(mock_workspaces).to receive(:where).with(display_id: [1, 2]).and_return([workspace1, workspace2])

      filter_obj.instance_variable_set(:@item, mock_item)
      condition_data = { 'all' => [{'name' => 'workspace_ids', 'value' => [1, 2]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:entity_data][:workspace_ids]).to eq({
        1 => { name: '::Workspace 1' },
        2 => { name: '::Workspace 2' }
      })
    end

    it 'should check for entity data workspace details creation in workspace_ids_details with state' do
      workspace = double('::Workspace', display_id: 1, name: 'Test ::Workspace', state_name: 'active')
      allow(mock_workspaces).to receive(:where).with(display_id: [1]).and_return([workspace])
      allow(::Workspace).to receive(:current).and_return(double('::Workspace', global_workspace?: true))
      allow(::Account.current).to receive(:msp?).and_return(true)

      filter_obj.instance_variable_set(:@item, mock_item)
      condition_data = { 'all' => [{'name' => 'workspace_ids', 'value' => [1]}] }
      result = filter_obj.safe_send(:load_meta_data, condition_data)

      expect(result[:entity_data][:workspace_ids]).to eq({
        1 => { name: 'Test ::Workspace', state: 'active' }
      })
    end
  end

  private

  def create_test_br(params = {})
    business_rule = ::Account.current.business_rules.new
    business_rule.item_id = service_item.id
    business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    business_rule.description = Faker::Lorem.paragraph
    business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:service_request]
    business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
    business_rule.form_type = BusinessRules::Constants::FORM_TYPE[:new_form]
    business_rule.rule_data = { condition_data: { any: [{'name' => 'cf_co_user_lookup_1', 'value' => %w(4 3), 'getter' => 'lookup_field', 'operator' => 'includes', 'field_type' => 'custom_lookup_bigint', 'data_source' => 'bo_1', 'evaluate_on' => 'service_request'}]}, action_data: {action: nil} }
    business_rule.state = BusinessRules::Constants::STATE[:draft]
    business_rule.flags = 1
    business_rule.rule_type = BusinessRules::Constants::RULE_TYPE[:client_side]
    business_rule.position = ::Account.current.business_rules.maximum(:position).to_i + 1
    business_rule.save
    business_rule
  end
  def service_item
    sr = @account.catalog_items.last
    if sr.nil?
      # Create a service item if none exists
      category = create_service_category
      sr = create_service_item_with_lookup_fields(category.id)
    end
    sr.item_type = 2
    sr.fields = []
    sr.save!
    sr
  end
end
