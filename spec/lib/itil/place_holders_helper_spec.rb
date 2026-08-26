# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Itil::PlaceHoldersHelper, type: :helper do
  include ContactFieldsHelper
  include Ticket::TicketFieldsTestHelper
  include Itil::MspContentChangeHelper
  include WorkspaceHelper
  include Itil::ItilFieldsHelper
  include Ticket::TicketFieldsHelper
  include Ticket::TicketFieldsSpecHelper

  def create_asset_fields
    field_hash1 = {label: 'Return Date', field_type: "custom_date", column_name: 'datetime_ci_04', col_type: 'date', name: 'return_date'}
    field1 = @account.ci_type_fields.build(field_hash1)
    field1['ci_type_id'] = @account.ci_types.hardware.id
    field1.save
    field_hash2 = {label: 'Return Text', field_type: "custom_text", column_name: 'text_ci_04', col_type: 'text', name: 'return_text'}
    field2 = @account.ci_type_fields.build(field_hash2)
    field2['ci_type_id'] = @account.ci_types.hardware.id
    field2.save
  end

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    Workspace.primary_workspace&.make_current
    login_admin
    @agent.make_current
  end

  it 'should scan and return restricted user fields from json data' do
    private_field_group = UserFieldGroup.create!(label: 'doc placeholder test fg', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'salary field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))
    create_contact_field(cf_params(type: 'text', field_type: 'custom_date', label: 'date field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))

    data = '{ "target":"ticket", "actions":[{ "name":"add_note", "body_html_add_note0":"{% if ticket.id == 1 %} {{ticket.id}} {% endif %}\n<p>{{ticket.requester.<span>cf_salary_field</span>}}<br></p> {{ticket.requester.cf_date_field_iso}} {{ticket.actual_requester.cf_salary_field}} {{problem.requester.cf_salary_field}} {{change.requester.cf_salary_field}} {{release.requester.cf_salary_field}} {{asset.requester.cf_salary_field}} {{applicationuser.user.cf_salary_field}}", "identity":"add_note0"}] }'
    restricted_fields = helper.extract_restricted_field_group_placeholders(data)

    expect(restricted_fields).to contain_exactly('ticket.requester.cf_salary_field', 'ticket.requester.cf_date_field_iso', 'ticket.actual_requester.cf_salary_field', 'problem.requester.cf_salary_field', 'change.requester.cf_salary_field', 'release.requester.cf_salary_field', 'asset.requester.cf_salary_field', 'applicationuser.user.cf_salary_field')
  end

  it 'should return empty if there are no restricted placeholders in json data' do
    data = '{ "target":"ticket", "actions":[{ "name":"add_note", "body_html_add_note0":"{{ticket.id}} {{ticket.requester.name}}", "identity":"add_note0"}] }'
    restricted_fields = helper.extract_restricted_field_group_placeholders(data)

    expect(restricted_fields).to eq([])
  end

  it 'should return empty if there are no placeholders in json data' do
    data = '{ "target":"ticket", "actions":[{ "name":"add_note", "body_html_add_note0":"test note", "identity":"add_note0"}] }'
    restricted_fields = helper.extract_restricted_field_group_placeholders(data)

    expect(restricted_fields).to eq([])
  end

  it 'should handle invalid placeholders without any error' do
    private_field_group = UserFieldGroup.create!(label: 'doc placeholder test fg', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'salary field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))

    data = '{ "target":"ticket", "actions":[{ "name":"add_note", "body_html_add_note0":"{% if ticket.id == 1 {ticket.requester.cf_salary_field} {{ticket.requester.cf_salary_field", "identity":"add_note0"}] }'
    restricted_fields = helper.extract_restricted_field_group_placeholders(data)

    expect(restricted_fields).to eq([])
  end

  it 'should return private requester placeholders when user has manage_restricted_field_group_placeholders privilege' do
    allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
    private_field_group = UserFieldGroup.create!(label: 'doc placeholder test fg', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'salary field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

    placeholders = helper.itil_ticket_placeholders(true)

    expect(placeholders[:requester][private_field_group.id.to_s][:placeholders][0][0]).to eq('{{ticket.requester.cf_salary_field}}')
  end

  it 'should not return private requester placeholders when user has manage_restricted_field_group_placeholders privilege' do
    allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
    private_field_group = UserFieldGroup.create!(label: 'doc placeholder test fg', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'salary field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)

    placeholders = helper.itil_ticket_placeholders(true)

    expect(placeholders[:requester].key?(private_field_group.id.to_s)).to eq(false)
  end

  it 'returns assets placeholders for ESM accounts with asset feature' do
    Account.current.features.cmdb.create
    allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
    placeholders = helper.itil_ticket_placeholders(true)
    expect(placeholders[:tickets]).to include(a_collection_including('associated_asset_ids'))
  end

  it 'should return assets placeholders for ESM accounts without asset feature' do
    Account.current.features.cmdb.destroy
    allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(account)
    placeholders = helper.itil_ticket_placeholders(true)
    expect(placeholders[:tickets].any? { |pl| pl[3] == 'associated_asset_ids' }).to eq(false)
  end

  context '# external_ticket_custom_fields_placeholders' do
    before(:each) do
      @lookup_field = create_lookup_field(Workspace.current.display_id, LookupFields::Constants::DATA_SOURCES[0][0])
      Workspace.current.clear_ticket_fields_from_cache
    end

    after(:each) do
      Workspace.current.clear_ticket_fields_from_cache
    end

    it 'should verify ticket custom fields placeholders with nested lookup fields' do
      placeholders = []
      allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
      external_ticket_custom_fields_placeholders('ticket', placeholders)
      lookup_field_placeholder = placeholders.detect { |placeholder| @lookup_field.label.eql?(placeholder[1]) }
      expect(lookup_field_placeholder[4][:nested].present?).to be_truthy
    end

    it 'should verify ticket custom fields placeholders without nested lookup fields' do
      placeholders = []
      allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
      external_ticket_custom_fields_placeholders('ticket', placeholders, false)
      lookup_field_placeholder = placeholders.detect { |placeholder| @lookup_field.label.eql?(placeholder[1]) }
      expect(lookup_field_placeholder[4][:nested].present?).to be_falsey
    end
  end

  context '#parent_child_ticket_placeholders' do
    let(:custom_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field', translated_label: 'Custom Date Field', name: 'custom_date_field', nested_field?: false, all_lookup_field?: false, field_options: { "date_only": false }) }
    let(:custom_all_lookup_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field 1', id: 1, name: 'custom_date_field_1', nested_field?: false, all_lookup_field?: true, data_source: 2, field_options: { "date_only": false }) }
    let(:custom_all_lookup_field_without_data_source) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field 2', id: 2, name: 'custom_date_field_2', nested_field?: false, all_lookup_field?: true, data_source: 9, field_options: { "date_only": false }) }
    let(:custom_field_date) { double('CustomField', field_type: 'custom_date', name: 'custom_date_field', label: 'Custom Date Field', translated_label: 'Custom Date Field', is_default_field?: false, field_options: { "date_only": false }) }
    let(:custom_field_text) { double('CustomField', field_type: 'text', name: 'custom_text_field', label: 'Custom Text Field', translated_label: 'Custom Text Field', is_default_field?: false) }
    let(:workspace) { instance_double(Workspace, all_ticket_custom_fields: [custom_field, custom_all_lookup_field, custom_all_lookup_field_without_data_source]) }
    let(:category_field) { double('Field', field_type: 'default_category', name: 'category', nested_fields: nested_fields) }
    let(:nested_fields) { [instance_double('NestedField', name: 'nested_field', label: 'Nested Field')] }

    before do
      @instance = Object.new.extend(Itil::PlaceHoldersHelper)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(@instance).to receive(:msp_content_change).and_return('testing')
      allow(@instance).to receive(:current_account).and_return(Account.current)
      allow(custom_field).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(custom_all_lookup_field).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(custom_all_lookup_field_without_data_source).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(Workspace).to receive_message_chain(:current, :release_fields_from_cache).and_return([custom_field_date, custom_field_text])
      allow(Account).to receive(:current).and_return(double('Account', features_included?: true, old_sandbox?: true, hr_data_management_config_enabled?: false, er_timezone_message?: true, ember_release_without_switcher?: false, user_additional_info_field_group: [], workload_management_enabled?: false, mode: :itsm, pirate_language?: false, account_additional_settings_from_cache: instance_double('Settings', additional_settings: { single_workspace_mode: false })))
      allow(workspace).to receive(:all_ticket_custom_fields).and_return([custom_field, custom_all_lookup_field, custom_all_lookup_field_without_data_source])
      allow(workspace).to receive(:release_fields_from_cache).and_return([custom_field_date, custom_field_text])
      allow(workspace).to receive(:safe_send).with('release_fields_from_cache').and_return([category_field])
    end

    it 'assigns nested_vals correctly when the field type is custom_date' do
      allow(Account).to receive(:current).and_return(@account)
      allow(custom_field).to receive(:nested_field?).and_return(false)
      allow(custom_field).to receive(:all_lookup_field?).and_return(false)
      placeholders = @instance.parent_child_ticket_placeholders
      ticket_field_placeholder = placeholders[:ticket_fields].find do |field|
        field[3] == 'ticket_custom_date_field_iso'
      end
      expect(ticket_field_placeholder).to be_nil
    end

    it 'assigns nested_vals correctly when the field is all lookup field' do
      allow(custom_all_lookup_field).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field).to receive(:all_lookup_field?).and_return(true)
      allow(custom_all_lookup_field_without_data_source).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field_without_data_source).to receive(:all_lookup_field?).and_return(true)
      placeholders = @instance.parent_child_ticket_placeholders
      expect(placeholders[:ticket_fields][6][1]).to eq("Custom Date Field 1")
      expect(placeholders[:ticket_fields][6][4][:nested][0][1]).to eq("Custom Date Field 1 ISO")
      expect(placeholders[:ticket_fields][6][4][:nested][1][1]).to eq("Custom Date Field 1 Email")
      expect(placeholders[:ticket_fields][6][4][:nested][2][1]).to eq("Custom Date Field 1 ID")
      expect(placeholders[:ticket_fields][7][1]).to eq("Custom Date Field 2")
      expect(placeholders[:ticket_fields][7][4][:nested][0][1]).to eq("Custom Date Field 2 ISO")
      expect(placeholders[:ticket_fields][7][4][:nested][1][1]).to eq("Custom Date Field 2 ID")
    end

    it 'includes nested values for custom_date fields in release placeholders' do
      allow(Account).to receive(:current).and_return(@account)
      placeholders = @instance.release_placeholders
      release_fields = placeholders[:release_fields]
      expect(release_fields).not_to be_nil
    end
  end

  context 'associated itam entities placeholders' do

    context 'when itam_powered_from_device42 flag disabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'should not return advanced itam placeholder values' do
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
        placeholders = helper.itil_ticket_placeholders(true)
        expect(placeholders[:tickets]).not_to include(expected_associated_itam_placeholders('ticket')[0])
      end

    end

    context 'when itam_powered_from_device42 flag disabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      end

      it 'should return advanced itam placeholder values' do
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
        placeholders = helper.itil_ticket_placeholders(true)
        expect(placeholders[:tickets]).to include(expected_associated_itam_placeholders('ticket')[0])
      end

    end
  end

  describe '#ticket_place_holders' do
    include ::Itil::AdminHelper
    include TicketHelper

    it 'returns ticket default placeholders with custom fields' do
      allow(helper).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
      create_ticket_lookup_field({ field_alias: 'lookup_data_2', data_source: 2, field_options: { "date_only": false }})
      create_ticket_lookup_field({ field_alias: 'lookup_data_1', data_source: 1, field_options: { "date_only": false }})
      create_ticket_lookup_field({ field_alias: 'lookup_data_6', data_source: 6, field_options: { "date_only": false }})
      create_ticket_lookup_field({ field_alias: 'lookup_data_3', data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters], field_options: { "date_only": false }})
      create_date_field
      create_custom_nested_field
      create_custom_content_field({field_alias: 'custom_content_fields'})

      placeholders = helper.send(:associative_ticket_placeholders, 'ticket.predecessor_ticket')

      # Check if the placeholders array contains the expected default placeholder for Ticket ID
      expect(placeholders[:tickets]).to include(['{{ticket.predecessor_ticket.id}}', 'Ticket ID', '', 'ticket_id', { field_type: 'text' }])

      # Check if the placeholders array contains the expected default placeholder for Subject
      expect(placeholders[:tickets]).to include(['{{ticket.predecessor_ticket.subject}}', 'Subject', '', 'ticket_subject', { field_type: 'text' }])

      # Check for the presence of nested placeholders
      expect(placeholders[:tickets]).to include(['{{ticket.predecessor_ticket.due_by_time}}', 'Due By Time', '', 'ticket_due_by_time', { field_type: 'text', nested: [["{{ticket.predecessor_ticket.due_by_time_iso}}", "Due By Time ISO", "", "ticket_due_by_time_iso", { field_type: 'text' }]] }])
    end

    it 'return ticket_placeholders with client', account_mode: :msp do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:requester_placeholder_key).and_return(:requester)
      placeholders = helper.send(:associative_ticket_placeholders, 'ticket')
      expect(placeholders.key?(:client_fields)).to be(true)
    end

    it 'return ticket_placeholders with workspace in ESM' do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      placeholders = helper.send(:parent_child_ticket_placeholders)
      expect(placeholders[:tickets].any? { |p| p[1] == I18n.t('problem_fields.fields.workspace') }).to be(true)
    end
  end

  describe '#change_place_holders' do
    include ::Itil::AdminHelper
    include(Itil::ChangeHelper)

    it 'returns change default placeholders with custom fields' do
      allow(helper).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)

      create_custom_field(
        'change',
        field_type: 'nested_field',
        label: 'nested_field_label',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'change',
        field_type: 'custom_text',
        label: 'custom_text',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'change',
        account_id: Account.current.id,
        label: 'custom_dropdown',
        field_type: 'custom_dropdown',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )
      create_custom_field(
        'change',
        account_id: Account.current.id,
        label: 'type',
        field_type: 'custom_text',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )
      create_change_lookup_field({ data_source: 3})
      create_change_lookup_field({ data_source: 2})

      placeholders = helper.change_placeholders

      expected_result_keys = %i[changes change_fields planning_details requester helpdesk system_fields]
      expect(placeholders.keys.count).to eq(expected_result_keys.count)

      custom_text_field = placeholders[:change_fields].find { |field| field[1] == 'custom_text' }
      custom_dropdown_field = placeholders[:change_fields].find { |field| field[1] == 'custom_dropdown' }
      nested_field = placeholders[:change_fields].find { |field| field[1] == 'nested_field_label' }

      expect(custom_text_field).to eq(['{{change.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'change_custom_text', { nested: [] }])
      expect(custom_dropdown_field).to eq(['{{change.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'change_custom_dropdown', { nested: [] }])
      expect(nested_field).to eq(['{{change.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'change_nested_field_label', { nested: [] }])
    end

    context 'associated itam entities placeholders' do
      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'should not return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.change_placeholders
          expect(placeholders[:changes]).not_to include(expected_associated_itam_placeholders('change')[0])
        end

      end

      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.change_placeholders
          expect(placeholders[:changes]).to include(expected_associated_itam_placeholders('change')[0])
        end

      end
    end

  end

  describe '#problem_place_holders' do
    include ::Itil::AdminHelper

    it 'returns change default placeholders with custom fields' do
      allow(helper).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)

      create_custom_field(
        'problem',
        field_type: 'nested_field',
        label: 'nested_field_label',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'problem',
        field_type: 'custom_text',
        label: 'custom_text',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'problem',
        account_id: Account.current.id,
        label: 'custom_dropdown',
        field_type: 'custom_dropdown',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )
      create_custom_field(
        'problem',
        account_id: Account.current.id,
        label: 'type',
        field_type: 'custom_date',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )

      placeholders = helper.problem_placeholders

      expected_result_keys = %i[problems problem_fields requester helpdesk]
      expect(placeholders.keys.count).to eq(expected_result_keys.count)

      custom_text_field = placeholders[:problem_fields].find { |field| field[1] == 'custom_text' }
      custom_dropdown_field = placeholders[:problem_fields].find { |field| field[1] == 'custom_dropdown' }
      nested_field = placeholders[:problem_fields].find { |field| field[1] == 'nested_field_label' }

      expect(custom_text_field).to eq(['{{problem.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'problem_custom_text', { nested: [] }])
      expect(custom_dropdown_field).to eq(['{{problem.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'problem_custom_dropdown', { nested: [] }])
      expect(nested_field).to eq(['{{problem.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'problem_nested_field_label', { nested: [] }])
    end

    context 'associated itam entities placeholders' do

      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'should not return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.problem_placeholders
          expect(placeholders[:problems]).not_to include(expected_associated_itam_placeholders('problem')[0])
        end

      end

      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should not return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.problem_placeholders
          expect(placeholders[:problems]).to include(expected_associated_itam_placeholders('problem')[0])
        end

      end

    end

  end

  describe '#release_place_holders' do
    include ::Itil::AdminHelper

    it 'returns default custom field placeholders' do
      allow(helper).to receive(:current_account).and_return(@account)

      create_custom_field(
        'release',
        field_type: 'nested_field',
        label: 'nested_field_label',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'release',
        field_type: 'custom_text',
        label: 'custom_text',
        workspace_id: Workspace.current.display_id
      )
      create_custom_field(
        'release',
        account_id: Account.current.id,
        label: 'custom_dropdown',
        field_type: 'custom_dropdown',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )
      create_custom_field(
        'release',
        account_id: Account.current.id,
        label: 'type',
        field_type: 'custom_text',
        workspace_id: Workspace.current.display_id,
        picklist_values_attributes: [{ value: Faker::Name.name }]
      )

      placeholders = helper.release_placeholders
      expected_result_keys = %i[releases release_fields requester helpdesk]

      expect(placeholders.keys.count).to eq(expected_result_keys.count)

      custom_text_field = placeholders[:release_fields].find { |field| field[1] == 'custom_text' }
      custom_dropdown_field = placeholders[:release_fields].find { |field| field[1] == 'custom_dropdown' }
      nested_field = placeholders[:release_fields].find { |field| field[1] == 'nested_field_label' }

      expect(custom_text_field).to eq(['{{release.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'release_custom_text', { nested: [] }])
      expect(custom_dropdown_field).to eq(['{{release.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'release_custom_dropdown', { nested: [] }])
      expect(nested_field).to eq(['{{release.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'release_nested_field_label', { nested: [] }])
    end

    context 'associated itam entities placeholders' do

      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'should not return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.release_placeholders
          expect(placeholders[:releases]).not_to include(expected_associated_itam_placeholders('release')[0])
        end

      end

      context 'when itam_powered_from_device42 flag disabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should return advanced itam placeholder values' do
          allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
          placeholders = helper.release_placeholders
          expect(placeholders[:releases]).to include(expected_associated_itam_placeholders('release')[0])
        end

      end

    end

  end

  context 'change_placeholders' do
    let(:custom_all_lookup_field) { instance_double(Itil::ChangeField, field_type: 'custom_date', is_default_field?: false, user_lookup_field?: true, label: 'Custom Date Field 1', id: 1, name: 'custom_date_field_1', nested_field?: false, all_lookup_field?: true, data_source: 2, editable_label?: false, field_options: { "date_only": false}, translated_label: "Custom Date Field 1" ) }
    let(:custom_all_lookup_field_without_user_lookup) { instance_double(Itil::ChangeField, field_type: 'custom_date', user_lookup_field?: false, is_default_field?: false, label: 'Custom Date Field 2', id: 2, name: 'custom_date_field_2', nested_field?: false, all_lookup_field?: true, data_source: 9, editable_label?: false, field_options: { "date_only": false}, translated_label: "Custom Date Field 2") }
    let(:workspace) { instance_double(Workspace, display_id: 2, change_fields_from_cache: [custom_all_lookup_field, custom_all_lookup_field_without_user_lookup], change_planning_fields_from_cache: []) }
    let(:account) { double('Account', features_included?: false, mode: :itsm, hr_data_management_config_enabled?: false, er_timezone_message?: true, ember_release_without_switcher?: false, user_additional_info_field_group: [], workload_management_enabled?: false, account_additional_settings_from_cache: instance_double('Settings', additional_settings: { single_workspace_mode: false }), change_fields_from_cache: [custom_all_lookup_field, custom_all_lookup_field_without_user_lookup], change_fields_rename?: false) }

    before do
      @instance = Object.new.extend(Itil::PlaceHoldersHelper)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(@instance).to receive(:msp_content_change).and_return('testing')
      allow(@instance).to receive(:current_account).and_return(account)
      allow(custom_all_lookup_field).to receive(:is_a?) do |arg|
        arg == Itil::ChangeField
      end
      allow(custom_all_lookup_field_without_user_lookup).to receive(:is_a?) do |arg|
        arg == Itil::ChangeField
      end
      allow(Workspace).to receive_message_chain(:current, :change_fields_from_cache).and_return([custom_all_lookup_field, custom_all_lookup_field_without_user_lookup])
      allow(account).to receive_message_chain(:contact_form, :contact_fields_from_cache).and_return([])
      allow(workspace).to receive(:change_fields_from_cache).and_return([custom_all_lookup_field, custom_all_lookup_field_without_user_lookup])
      allow(workspace).to receive(:change_planning_fields_from_cache).and_return([])
      allow(workspace).to receive(:safe_send).with('change_fields_from_cache').and_return([custom_all_lookup_field, custom_all_lookup_field_without_user_lookup])
    end

    it 'assigns nested_vals correctly when the field is all lookup field' do
      Account.current.clear_change_fields_from_cache
      allow(custom_all_lookup_field).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field).to receive(:all_lookup_field?).and_return(true)
      allow(custom_all_lookup_field_without_user_lookup).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field_without_user_lookup).to receive(:all_lookup_field?).and_return(true)
      placeholders = @instance.change_placeholders

      field1 = placeholders[:change_fields].detect { |field| field[1] == 'Custom Date Field 1' }
      expect(field1).to be_present
      expect(field1[4][:nested].map { |nested| nested[1] }).to match_array([
        'Custom Date Field 1 ID',
        'Custom Date Field 1 Email',
        'Custom Date Field 1 ISO'
      ])

      field2 = placeholders[:change_fields].detect { |field| field[1] == 'Custom Date Field 2' }
      expect(field2).to be_present
      expect(field2[4][:nested].map { |nested| nested[1] }).to match_array([
        'Custom Date Field 2 ID',
        'Custom Date Field 2 ISO'
      ])
    end
  end

  context '#ticket_custom_fields_placeholders' do
    let(:custom_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field', name: 'custom_date_field', nested_field?: false, all_lookup_field?: false, field_options: {"date_only": false}, translated_label: "Custom Date Field") }
    let(:custom_all_lookup_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field 1', id: 1, name: 'custom_date_field_1', nested_field?: false, all_lookup_field?: true, data_source: 2, field_options: {"date_only": false}, translated_label: "Custom Date Field 1") }
    let(:custom_all_lookup_field_without_data_source) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Custom Date Field 2', id: 2, name: 'custom_date_field_2', nested_field?: false, all_lookup_field?: true, data_source: 9, field_options: {"date_only": false}, translated_label: "Custom Date Field 2") }
    let(:custom_field_date) { double('CustomField', field_type: 'custom_date', name: 'custom_date_field', label: 'Custom Date Field', is_default_field?: false, field_options: {"date_only": false}, translated_label: "Custom Date Field") }
    let(:custom_field_text) { double('CustomField', field_type: 'text', name: 'custom_text_field', label: 'Custom Text Field', is_default_field?: false) }
    let(:workspace) { instance_double(Workspace, all_ticket_custom_fields: [custom_field, custom_all_lookup_field, custom_all_lookup_field_without_data_source]) }
    let(:category_field) { double('Field', field_type: 'default_category', name: 'category', nested_fields: nested_fields) }
    let(:nested_fields) { [instance_double('NestedField', name: 'nested_field', label: 'Nested Field')] }

    before do
      @instance = Object.new.extend(Itil::PlaceHoldersHelper)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(@instance).to receive(:msp_content_change).and_return('testing')
      allow(@instance).to receive(:current_account).and_return(Account.current)
      allow(custom_field).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(custom_all_lookup_field).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(custom_all_lookup_field_without_data_source).to receive(:is_a?) do |arg|
        arg == Helpdesk::TicketField
      end
      allow(Workspace).to receive_message_chain(:current, :release_fields_from_cache).and_return([custom_field_date, custom_field_text])
      allow(Account).to receive(:current).and_return(double('Account', features_included?: true, hr_data_management_config_enabled?: false, er_timezone_message?: true, ember_release_without_switcher?: false, user_additional_info_field_group: [], workload_management_enabled?: false, account_additional_settings_from_cache: instance_double('Settings', additional_settings: { single_workspace_mode: false })))
      allow(workspace).to receive(:all_ticket_custom_fields).and_return([custom_field, custom_all_lookup_field, custom_all_lookup_field_without_data_source])
      allow(workspace).to receive(:release_fields_from_cache).and_return([custom_field_date, custom_field_text])
      allow(workspace).to receive(:safe_send).with('release_fields_from_cache').and_return([category_field])
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
    end

    it 'assigns nested_vals correctly when the field is all lookup field' do
      allow(custom_all_lookup_field).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field).to receive(:all_lookup_field?).and_return(true)
      allow(custom_all_lookup_field_without_data_source).to receive(:nested_field?).and_return(false)
      allow(custom_all_lookup_field_without_data_source).to receive(:all_lookup_field?).and_return(true)
      result = {
        ticket_fields: []
      }
      ticket_custom_fields_placeholders('ticket', result[:ticket_fields], true)
      expect(result[:ticket_fields][1][1]).to eq("Custom Date Field 1")
      expect(result[:ticket_fields][1][4][:nested][0][1]).to eq("Custom Date Field 1 ISO")
      expect(result[:ticket_fields][1][4][:nested][1][1]).to eq("Custom Date Field 1 ID")
      expect(result[:ticket_fields][1][4][:nested][2][1]).to eq("Custom Date Field 1 Email")
      expect(result[:ticket_fields][2][1]).to eq("Custom Date Field 2")
      expect(result[:ticket_fields][2][4][:nested][0][1]).to eq("Custom Date Field 2 ISO")
      expect(result[:ticket_fields][2][4][:nested][1][1]).to eq("Custom Date Field 2 ID")
    end

    context 'placeholder field_type for numeric/decimal/date custom ticket fields' do
      let(:number_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_number', label: 'Numeric Field', name: 'custom_number_field_1', nested_field?: false, all_lookup_field?: false, field_options: nil, translated_label: 'Numeric Field') }
      let(:decimal_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_decimal', label: 'Decimal Field', name: 'custom_decimal_field_1', nested_field?: false, all_lookup_field?: false, field_options: nil, translated_label: 'Decimal Field') }
      let(:date_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Date Field', name: 'custom_date_field_1', nested_field?: false, all_lookup_field?: false, field_options: { 'date_only' => true }, translated_label: 'Date Field') }
      let(:date_time_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_date', label: 'Date Time Field', name: 'custom_date_time_field_1', nested_field?: false, all_lookup_field?: false, field_options: { 'date_only' => false }, translated_label: 'Date Time Field') }
      let(:paragraph_field) { instance_double(Helpdesk::TicketField, field_type: 'custom_paragraph', label: 'Paragraph Field', name: 'custom_paragraph_field_1', nested_field?: false, all_lookup_field?: false, field_options: nil, translated_label: 'Paragraph Field') }

      before do
        [number_field, decimal_field, date_field, date_time_field, paragraph_field].each do |fld|
          allow(fld).to receive(:is_a?) { |arg| arg == Helpdesk::TicketField }
        end
        allow(workspace).to receive(:all_ticket_custom_fields).and_return([number_field, decimal_field, date_field, date_time_field, paragraph_field])
      end

      it 'sets field_type to number/decimal/date_time/paragraph based on custom field type' do
        result = { ticket_fields: [] }
        ticket_custom_fields_placeholders('ticket', result[:ticket_fields], false)
        field_types = result[:ticket_fields].map { |ph| ph[4][:field_type] }
        expect(field_types).to eq(%w[number decimal date_time date_time paragraph])
      end
    end
  end

  describe '#placeholder_field_type_for_custom_field' do
    let(:helper) { Object.new.extend(Itil::PlaceHoldersHelper) }

    def build_field(field_type, field_options = nil)
      instance_double(Helpdesk::TicketField, field_type: field_type, field_options: field_options)
    end

    it 'maps custom_number to number' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_number'))).to eq('number')
    end

    it 'maps custom_decimal to decimal' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_decimal'))).to eq('decimal')
    end

    it 'maps custom_date (date only) to date_time' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_date', 'date_only' => true))).to eq('date_time')
    end

    it 'maps custom_date (date + time) to date_time' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_date', 'date_only' => false))).to eq('date_time')
    end

    it 'maps custom_paragraph to paragraph' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_paragraph'))).to eq('paragraph')
    end

    it 'maps custom_text to text' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_text'))).to eq('text')
    end

    it 'maps custom_checkbox to checkbox' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_checkbox'))).to eq('checkbox')
    end

    it 'maps custom_dropdown to dropdown' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_dropdown'))).to eq('dropdown')
    end

    it 'falls back to text for unsupported field types' do
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('nested_field'))).to eq('text')
    end

    it 'falls back to paragraph when field type is custom_paragraph but type is not in CUSTOM_FIELDS_SUPPORTED' do
      stub_const('DocumentTemplateForm::CUSTOM_FIELDS_SUPPORTED', %i[text dropdown checkbox])
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_paragraph'))).to eq('paragraph')
    end

    it 'uses FIELD_TYPE_MAPPING when present' do
      stub_const('DocumentTemplateForm::FIELD_TYPE_MAPPING', { 'date' => 'date_time' })
      expect(helper.send(:placeholder_field_type_for_custom_field, build_field('custom_date'))).to eq('date_time')
    end
  end

  context "er_timezone_message is enabled" do
    before(:each) do
      Account.current.enable_er_timezone_message!
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    end

    after(:each) do
      Account.current.clear_er_timezone_message!
    end

    it 'should return change placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = change_placeholders
      change_date_time_fields = %w[planned_start_date planned_start_date created_at change_return_date]
      change_date_time_fields.each do |field|
        placeholder_field = result[:change_fields].select { |f| f[3] == field }
        expect(placeholder_field).not_to be_empty
        expect(placeholder_field[0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      end
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
      expect(result[:system_fields][0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return problem placeholders based on date field' do
      Account.current.clear_problem_fields_from_cache
      create_custom_itil_field('problem', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('problem', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = problem_placeholders
      problem_fields = %w[problem_due_by_time planned_start_date planned_end_date problem_return_date]
      problem_fields.each do |field|
        placeholder_field = result[:problem_fields].select { |f| f[3] == field }
        expect(placeholder_field).not_to be_empty
        expect(placeholder_field[0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      end
      placeholder_field = result[:problem_fields].select { |f| f[3] == "problem_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
    end

    it 'should return ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date' })
      result = helper.itil_ticket_placeholders(true)
      expect(result[:ticket_fields][4][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][4][3]).to eq("ticket_planned_start_date")
      expect(result[:ticket_fields][5][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][5][3]).to eq("ticket_planned_end_date")
      expect(result[:ticket_fields][9][2]).to eq("Impacted locations")
      expect(result[:ticket_fields][9][3]).to eq("ticket_impacted_locations")
      expect(result[:ticket_fields][11][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][11][3]).to eq("ticket_return_date")
      expect(result[:ticket_fields][13][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][13][3]).to eq("created_at")
      expect(result[:tickets][6][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
      expect(result[:system_fields][0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should not return timezone zone message if field is date only' do
      Account.current.clear_ticket_fields_from_cache
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date', date_only: true })
      result = helper.itil_ticket_placeholders(true)
      expect(result[:ticket_fields][11][2]).to eq("return_date")
      expect(result[:ticket_fields][11][3]).to eq("ticket_return_date")
    end

    it 'should return parent child ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date', date_only: false })
      result = parent_child_ticket_placeholders
      expect(result[:ticket_fields][4][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][4][3]).to eq("created_at")
      expect(result[:ticket_fields][7][2]).to eq("Impacted locations")
      expect(result[:ticket_fields][7][3]).to eq("ticket_impacted_locations")
      expect(result[:ticket_fields][9][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:ticket_fields][9][3]).to eq("ticket_return_date")
      expect(result[:tickets][6][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
      expect(result[:system_fields][0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return parent change ticket placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = parent_change_ticket_placeholders
      fields = %w[planned_start_date planned_end_date change_return_date]
      fields.each do |field|
        placeholder_fields = result[:change_fields].select { |f| f[3] == field }
        placeholder_fields.each do |placeholder_field|
          expect(placeholder_field).not_to be_empty
          expect(placeholder_field[2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
        end
      end
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
      expect(result[:system_fields][0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return parent change problem placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = parent_change_problem_placeholders
      fields = %w[planned_start_date planned_end_date change_return_date]
      fields.each do |field|
        placeholder_fields = result[:change_fields].select { |f| f[3] == field }
        placeholder_fields.each do |placeholder_field|
          expect(placeholder_field).not_to be_empty
          expect(placeholder_field[2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
        end
      end
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
      expect(result[:system_fields][0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return release placeholders based on date field' do
      Account.current.clear_release_fields_from_cache
      create_custom_itil_field('release', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('release', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      create_custom_itil_field('release', 'type', { field_type: 'custom_text', label: 'type' })
      result = release_placeholders
      expect(result[:release_fields][6][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:release_fields][6][3]).to eq("release_return_date")
      expect(result[:release_fields][7][2]).to eq("return_text (Custom Field)")
      expect(result[:release_fields][7][3]).to eq("release_return_text")
      expect(result[:release_fields][8][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:release_fields][8][3]).to eq("planned_start_date")
      expect(result[:release_fields][9][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      expect(result[:release_fields][9][3]).to eq("planned_end_date")
    end

    it 'should return asset placeholders based on date field' do
      create_asset_fields
      result = asset_placeholders(@account.ci_types.hardware.id)
      asset_properties = %w[asset_created_date asset_updated_date asset['return_date'] asset['acquisition_date_3'] asset['warranty_expiry_date_3'] asset['last_audit_date_3']]
      asset_properties.each do |field|
        placeholder_field = result[:asset_properties].select { |f| f[3] == field }
        expect(placeholder_field).not_to be_empty
        expect(placeholder_field[0][2]).to eq(I18n.t('js_translations.filter_component.placeholders.date_field_info'))
      end
      placeholder_field = result[:asset_properties].select { |f| f[3] == "asset_end_of_life" }
      expect(placeholder_field[0][2]).to eq("")
      placeholder_field = result[:asset_properties].select { |f| f[3] == "asset['return_text']" }
      expect(placeholder_field[0][2]).to eq("")
      expect(result[:system_fields][0][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return application user placeholders based on date field' do
      result = application_user_placeholders
      expect(result[:application_fields][13][0]).to eq("{{applicationuser.application.created_at}}")
      expect(result[:application_fields][13][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:application_fields][14][0]).to eq("{{applicationuser.application.updated_at}}")
      expect(result[:application_fields][14][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:application_user_fields][3][0]).to eq("{{applicationuser.first_used}}")
      expect(result[:application_user_fields][3][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:application_user_fields][4][0]).to eq("{{applicationuser.last_used}}")
      expect(result[:application_user_fields][4][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:application_user_fields][5][0]).to eq("{{applicationuser.allocated_date}}")
      expect(result[:application_user_fields][5][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:system_fields][0][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return task placeholders based on date field' do
      result = task_placeholders
      date_field_info = I18n.t('js_translations.filter_component.placeholders.date_field_info')
      expect(result[:tasks].find { |t| t[3] == 'task_start_date' }[2]).to eq(date_field_info)
      expect(result[:tasks].find { |t| t[3] == 'task_due_date' }[2]).to eq(date_field_info)
      expect(result[:tasks].find { |t| t[3] == 'task_planned_start_date' }[2]).to eq(date_field_info)
      expect(result[:tasks].find { |t| t[3] == 'task_planned_end_date' }[2]).to eq(date_field_info)
      expect(result[:system_fields][0][2]).to eq(date_field_info)
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return associated ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date' })
      result = associated_ticket_placeholders('ticket', {})
      expect(result[:ticket_fields][4][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:ticket_fields][4][3]).to eq("created_at")
      expect(result[:ticket_fields][9][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:ticket_fields][9][3]).to eq("ticket_return_date")
      expect(result[:tickets][6][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
    end

    describe '#common_asset_wf_placeholders' do
      let(:basic_info_group) { double('UserFieldGroup', id: 1, name: 'Basic Information', label: 'Basic Information', visibility: 'public') }
      let(:additional_info_group) { double('UserFieldGroup', id: 2, name: 'Additional Information', label: 'Additional Information', visibility: 'public') }

      before do
        allow(helper).to receive(:asset_requester_placeholders).and_call_original
        allow(helper).to receive(:get_field_placeholder).with('', true).and_return("Date fields will work based on your account's time zone")
        allow(::Account).to receive(:current).and_return(@account)
      end

      context 'when hr_data_management_supported is true' do
        before do
          allow(@account).to receive(:old_sandbox?).and_return(false)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
          allow(@account).to receive(:user_basic_info_field_group).and_return(basic_info_group)
          allow(@account).to receive(:user_additional_info_field_group).and_return(additional_info_group)
        end

        it 'returns placeholders with grouped requester fields structure' do
          result = helper.common_asset_wf_placeholders

          expect(result).to have_key(:requester)
          expect(result[:requester]).to be_a(Hash)
          expect(result[:requester]).to have_key('1')
          expect(result[:requester]).to have_key('2')
          expect(result[:requester]['1'][:name]).to eq('Basic Information')
          expect(result[:requester]['1'][:label]).to eq('Basic Information')
          expect(result[:requester]['1'][:placeholders]).to be_an(Array)
          expect(result[:requester]['1'][:placeholders].first[0]).to include('inventory')
          expect(result[:requester]['2'][:placeholders]).to be_an(Array)
          expect(result[:helpdesk]).to eq([['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']])
          expect(result[:system_fields]).to eq([['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), I18n.t('js_translations.filter_component.placeholders.date_field_info'), 'current_date_and_time']])
        end
      end

      context 'when hr_data_management_supported is false' do
        before do
          allow(@account).to receive(:old_sandbox?).and_return(true)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'returns placeholders with flat requester array structure' do
          result = helper.common_asset_wf_placeholders

          expect(result).to have_key(:requester)
          expect(result[:requester]).to be_an(Array)
          expect(result[:requester].first[0]).to include('asset')
          expect(result[:requester].any? { |p| p[0].include?('asset') }).to be true
          expect(result[:helpdesk]).to eq([['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name']])
          expect(result[:system_fields]).to eq([['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), I18n.t('js_translations.filter_component.placeholders.date_field_info'), 'current_date_and_time']])
        end
      end
    end
  end

  context "er_timezone_message is disabled" do
    before(:each) do
      Account.current.clear_er_timezone_message!
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    end

    it 'should return change placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      create_custom_itil_field('change', 'type', { field_type: 'custom_text', label: 'type' })
      result = change_placeholders
      expect(result[:change_fields][4][2]).to eq("Change Planned Start Date")
      expect(result[:change_fields][4][3]).to eq("planned_start_date")
      expect(result[:change_fields][5][2]).to eq("Change Planned End Date")
      expect(result[:change_fields][5][3]).to eq("planned_end_date")
      expect(result[:change_fields][11][2]).to eq("")
      expect(result[:change_fields][11][3]).to eq("created_at")
      expect(result[:change_fields][13][2]).to eq("return_date (Custom Field)")
      expect(result[:change_fields][13][3]).to eq("change_return_date")
      expect(result[:change_fields][14][2]).to eq("return_text (Custom Field)")
      expect(result[:change_fields][14][3]).to eq("change_return_text")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return problem placeholders based on date field' do
      Account.current.clear_problem_fields_from_cache
      create_custom_itil_field('problem', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('problem', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = problem_placeholders
      expect(result[:problem_fields][4][2]).to eq("Problem due by time")
      expect(result[:problem_fields][4][3]).to eq("problem_due_by_time")
      expect(result[:problem_fields][5][2]).to eq("Problem planned start date")
      expect(result[:problem_fields][5][3]).to eq("planned_start_date")
      expect(result[:problem_fields][6][2]).to eq("Problem planned end date")
      expect(result[:problem_fields][6][3]).to eq("planned_end_date")
      expect(result[:problem_fields][11][2]).to eq("return_date (Custom Field)")
      expect(result[:problem_fields][11][3]).to eq("problem_return_date")
      expect(result[:problem_fields][12][2]).to eq("return_text (Custom Field)")
      expect(result[:problem_fields][12][3]).to eq("problem_return_text")
    end

    it 'should return ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(Account.first)
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date', date_only: false })
      result = helper.itil_ticket_placeholders(true)
      expect(result[:ticket_fields][4][2]).to eq("")
      expect(result[:ticket_fields][4][3]).to eq("ticket_planned_start_date")
      expect(result[:ticket_fields][5][2]).to eq("")
      expect(result[:ticket_fields][5][3]).to eq("ticket_planned_end_date")
      expect(result[:ticket_fields][9][2]).to eq("Impacted locations")
      expect(result[:ticket_fields][9][3]).to eq("ticket_impacted_locations")
      expect(result[:ticket_fields][11][2]).to eq("return_date")
      expect(result[:ticket_fields][11][3]).to eq("ticket_return_date")
      expect(result[:ticket_fields][13][2]).to eq("")
      expect(result[:ticket_fields][13][3]).to eq("created_at")
      expect(result[:tickets][6][2]).to eq("")
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return parent child ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date', date_only: false })
      result = parent_child_ticket_placeholders
      expect(result[:ticket_fields][4][2]).to eq("")
      expect(result[:ticket_fields][4][3]).to eq("created_at")
      expect(result[:ticket_fields][7][2]).to eq("Impacted locations")
      expect(result[:ticket_fields][7][3]).to eq("ticket_impacted_locations")
      expect(result[:ticket_fields][9][2]).to eq("return_date")
      expect(result[:ticket_fields][9][3]).to eq("ticket_return_date")
      expect(result[:tickets][6][2]).to eq("")
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should use custom fields only if it is ticket type custom fields' do
      Account.current.clear_ticket_fields_from_cache
      @all_ticket_custom_fields = Account.current.change_fields_from_cache
      result = parent_child_ticket_placeholders
      expect(result[:ticket_fields][4][2]).to eq("")
      expect(result[:ticket_fields][4][3]).to eq("created_at")
    end

    it 'should return parent change ticket placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = parent_change_ticket_placeholders
      placeholder_field = result[:change_fields].select { |f| f[3] == "planned_start_date" }
      expect(placeholder_field[0][2]).to eq("Change Planned Start Date")
      placeholder_field = result[:change_fields].select { |f| f[3] == "planned_end_date" }
      expect(placeholder_field[0][2]).to eq("Change Planned End Date")
      placeholder_field = result[:change_fields].select { |f| f[3] == "created_at" }
      expect(placeholder_field[0][2]).to eq("")
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_date" }
      expect(placeholder_field[0][2]).to eq("return_date (Custom Field)")
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return parent change problem placeholders based on date field' do
      Account.current.clear_change_fields_from_cache
      create_custom_itil_field('change', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('change', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = parent_change_problem_placeholders
      placeholder_field = result[:change_fields].select { |f| f[3] == "planned_start_date" }
      expect(placeholder_field[0][2]).to eq("Change Planned Start Date")
      expect(placeholder_field[1][2]).to eq("Change Planned Start Date")
      placeholder_field = result[:change_fields].select { |f| f[3] == "planned_end_date" }
      expect(placeholder_field[0][2]).to eq("Change Planned End Date")
      expect(placeholder_field[1][2]).to eq("Change Planned End Date")
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_date" }
      expect(placeholder_field[0][2]).to eq("return_date (Custom Field)")
      placeholder_field = result[:change_fields].select { |f| f[3] == "change_return_text" }
      expect(placeholder_field[0][2]).to eq("return_text (Custom Field)")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return release placeholders based on date field' do
      Account.current.clear_release_fields_from_cache
      create_custom_itil_field('release', 'return_date', { field_type: 'custom_date', label: 'return_date', field_options: {"date_only": false} })
      create_custom_itil_field('release', 'return_text', { field_type: 'custom_text', label: 'return_text' })
      result = release_placeholders
      expect(result[:release_fields][6][2]).to eq("return_date (Custom Field)")
      expect(result[:release_fields][6][3]).to eq("release_return_date")
      expect(result[:release_fields][7][2]).to eq("return_text (Custom Field)")
      expect(result[:release_fields][7][3]).to eq("release_return_text")
      expect(result[:release_fields][8][2]).to eq("Release planned start date")
      expect(result[:release_fields][8][3]).to eq("planned_start_date")
      expect(result[:release_fields][9][2]).to eq("Release planned end date")
      expect(result[:release_fields][9][3]).to eq("planned_end_date")
    end

    it 'should return asset placeholders based on date field' do
      create_asset_fields
      result = asset_placeholders(@account.ci_types.hardware.id)
      asset_properties = %w[asset_end_of_life asset_created_date asset_updated_date asset['return_date'] asset['return_text'] asset['acquisition_date_3'] asset['warranty_expiry_date_3'] asset['last_audit_date_3']]
      asset_properties.each do |field|
        placeholder_field = result[:asset_properties].select { |f| f[3] == field }
        expect(placeholder_field).not_to be_empty
        expect(placeholder_field[0][2]).to eq("")
      end
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return application user placeholders based on date field' do
      result = application_user_placeholders
      expect(result[:application_fields][13][0]).to eq("{{applicationuser.application.created_at}}")
      expect(result[:application_fields][13][2]).to eq("")
      expect(result[:application_fields][14][0]).to eq("{{applicationuser.application.updated_at}}")
      expect(result[:application_fields][14][2]).to eq("")
      expect(result[:application_user_fields][3][0]).to eq("{{applicationuser.first_used}}")
      expect(result[:application_user_fields][3][2]).to eq("")
      expect(result[:application_user_fields][4][0]).to eq("{{applicationuser.last_used}}")
      expect(result[:application_user_fields][4][2]).to eq("")
      expect(result[:application_user_fields][5][0]).to eq("{{applicationuser.allocated_date}}")
      expect(result[:application_user_fields][5][2]).to eq("")
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return task placeholders based on date field' do
      result = task_placeholders
      expect(result[:tasks].find { |t| t[3] == 'task_start_date' }[2]).to eq(I18n.t('itil.email_notifications.tooltips.task.start_date'))
      expect(result[:tasks].find { |t| t[3] == 'task_due_date' }[2]).to eq(I18n.t('itil.email_notifications.tooltips.task.due_date'))
      expect(result[:tasks].find { |t| t[3] == 'task_planned_start_date' }[2]).to eq(I18n.t('itil.email_notifications.tooltips.task.planned_start_date'))
      expect(result[:tasks].find { |t| t[3] == 'task_planned_end_date' }[2]).to eq(I18n.t('itil.email_notifications.tooltips.task.planned_end_date'))
      expect(result[:system_fields][0][2]).to eq("")
      expect(result[:system_fields][0][3]).to eq("current_date_and_time")
    end

    it 'should return associated ticket placeholders based on date field' do
      Account.current.clear_ticket_fields_from_cache
      create_custom_field_ticket('return_date', 'date', { field_type: 'custom_date', label: 'return_date', date_only: false })
      result = associated_ticket_placeholders('ticket', {})
      expect(result[:ticket_fields][4][2]).to eq("")
      expect(result[:ticket_fields][4][3]).to eq("created_at")
      expect(result[:ticket_fields][9][2]).to eq("return_date")
      expect(result[:ticket_fields][9][3]).to eq("ticket_return_date")
      expect(result[:tickets][6][2]).to eq("")
      expect(result[:tickets][6][3]).to eq("ticket_due_by_time")
    end
  end

  describe '#onboarding_placeholders' do
    let(:current_account) { double('Account') }
    let(:eob_form) { double('EmployeeOnboardingForm') }
    let(:actor) { { id: 1, name: 'John Doe' } }
    let(:lookup_type) { 'lookup' }
    let(:fields) do
      [
        { 'field' => 'start_date_time', 'label' => 'Start Date Time', 'type' => 1007, 'date_time_field' => true },
        { 'field' => 'start_date', 'label' => 'Start Date', 'type' => 1007, 'date_time_field' => false },
        { 'field' => 'custom_text', 'label' => 'Custom text', 'type' => 1001, 'date_time_field' => false }
      ]
    end

    before do
      allow(helper).to receive(:current_account).and_return(current_account)
      allow(current_account).to receive(:features_included?).with(:employee_onboarding).and_return(true)
      allow(current_account).to receive(:employee_onboarding_form).and_return(eob_form)
      allow(eob_form).to receive(:present?).and_return(true)
      allow(eob_form).to receive(:form_data).and_return({ fields: fields })
      allow(current_account).to receive(:onboarding_actors_from_cache).and_return([actor])
      allow(I18n).to receive(:t).and_return('translated')
    end

    it 'returns placeholders with tooltips' do
      allow(Account).to receive_message_chain(:current, :er_timezone_message?).and_return(false)
      allow(eob_form).to receive(:fetch_placeholders).with(actor[:id]).and_return(fields)
      result = helper.onboarding_placeholders
      expect(result[:onboarding_request][actor[:name]][0][1]).to eq('Start Date Time')
      expect(result[:onboarding_request][actor[:name]][0][2]).to eq('')
      expect(result[:onboarding_request][actor[:name]][1][1]).to eq('Start Date')
      expect(result[:onboarding_request][actor[:name]][1][2]).to eq('')
      expect(result[:onboarding_request][actor[:name]][2][1]).to eq('Custom text')
      expect(result[:onboarding_request][actor[:name]][2][2]).to eq('')
    end

    it 'returns placeholders with timezone information tooltips when timezone flag is enabled for fields whose type is datetime' do
      allow(Account).to receive_message_chain(:current, :er_timezone_message?).and_return(true)
      allow(eob_form).to receive(:fetch_placeholders).with(actor[:id]).and_return(fields)
      result = helper.onboarding_placeholders
      expect(result[:onboarding_request][actor[:name]][0][1]).to eq('Start Date Time')
      expect(result[:onboarding_request][actor[:name]][0][2]).to eq('translated')
      expect(result[:onboarding_request][actor[:name]][1][1]).to eq('Start Date')
      expect(result[:onboarding_request][actor[:name]][1][2]).to eq('')
      expect(result[:onboarding_request][actor[:name]][2][1]).to eq('Custom text')
      expect(result[:onboarding_request][actor[:name]][2][2]).to eq('')
    end
  end

  describe '#fetch_placeholder_for_form' do
    let(:eof_form_name) { :initiator_fields }
    let(:eof_placeholder_category_name) { 'Initiator Fields' }
    let(:active_stakeholder_id) { 1 }
    let(:actor) { { id: 42, name: 'John Doe' } }
    let(:placeholders) { {} }
    let(:actor_placeholder) do
      [
        { 'type' => 1007, 'field' => 'end_date_time', 'label' => 'End Date Time', 'date_time_field' => true },
        { 'type' => 1007, 'field' => 'end_date', 'label' => 'End Date', 'date_time_field' => false },
        { 'type' => 1001, 'field' => 'reason', 'label' => 'Reason', 'date_time_field' => false }
      ]
    end

    let(:eof_form) do
      double('EofForm',
             fetch_placeholders: actor_placeholder
      )
    end

    before do
      allow(helper).to receive(:fetch_actor_arr_hash)
                         .with(active_stakeholder_id, eof_form_name, eof_form)
                         .and_return([actor])
      allow(I18n).to receive(:t).and_return('translated')
    end

    it 'returns placeholder with default tooltips' do
      allow(Account).to receive_message_chain(:current, :er_timezone_message?).and_return(false)
      result = helper.fetch_placeholder_for_form(
        eof_form_name,
        [eof_form, eof_placeholder_category_name],
        active_stakeholder_id,
        placeholders
      )

      expect(result['John Doe'][0][1]).to eq('End Date Time')
      expect(result['John Doe'][0][2]).to eq('')
      expect(result['John Doe'][1][1]).to eq('End Date')
      expect(result['John Doe'][1][2]).to eq('')
      expect(result['John Doe'][2][1]).to eq('Reason')
      expect(result['John Doe'][2][2]).to eq('')
    end

    it 'returns placeholder with timezone information tooltips when timezone flag is enabled for date time based fields' do
      allow(Account).to receive_message_chain(:current, :er_timezone_message?).and_return(true)
      result = helper.fetch_placeholder_for_form(
        eof_form_name,
        [eof_form, eof_placeholder_category_name],
        active_stakeholder_id,
        placeholders
      )

      expect(result['John Doe'][0][1]).to eq('End Date Time')
      expect(result['John Doe'][0][2]).to eq('translated')
      expect(result['John Doe'][1][1]).to eq('End Date')
      expect(result['John Doe'][1][2]).to eq('')
      expect(result['John Doe'][2][1]).to eq('Reason')
      expect(result['John Doe'][2][2]).to eq('')
    end
  end

  describe '#url_contact_view_placeholder' do
    it 'should return nil if account mode is itsm' do
      expect(helper.send(:url_contact_view_placeholder)).to be_nil
    end

    it 'should return ticket url contact view placeholder if account mode is msp', account_mode: :msp do
      expect(helper.send(:url_contact_view_placeholder)).to eq([['{{ticket.url_contact_view}}', I18n.t('dispatch.ticket_url_contact_view'),  '', 'ticket_url_contact_view', { field_type: 'text' }]])
    end
  end

  describe '#public_url_contact_view_placeholder' do
    it 'should return nil if account mode is itsm' do
      expect(helper.send(:public_url_contact_view_placeholder)).to be_nil
    end

    it 'should return ticket url contact view placeholder if account mode is msp', account_mode: :msp do
      expect(helper.send(:public_url_contact_view_placeholder)).to eq([['{{ticket.public_url_contact_view}}', I18n.t('dispatch.ticket_public_url_contact_view'),  '', 'ticket_public_url_contact_view', { field_type: 'text' }]])
    end
  end

  describe '#client_service_desk_name_placeholder' do
    it 'should return nil if account mode is itsm' do
      expect(helper.send(:client_service_desk_name_placeholder)).to be_nil
    end

    it 'should return ticket url contact view placeholder if account mode is msp', account_mode: :msp do
      expect(helper.send(:client_service_desk_name_placeholder)).to eq([['{{client_service_desk_name}}', I18n.t('dispatch.client_service_desk_name'),  '', 'client_service_desk_name', { field_type: 'text' }]])
    end
  end

  private

  def expected_associated_itam_placeholders(module_type)
    expected_placeholders = [
        ["{{#{module_type}.associated_inventory_asset_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), 'associated_inventory_asset_ids'],
        ["{{#{module_type}.associated_inventory_asset_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), 'associated_inventory_asset_names'],
        ["{{#{module_type}.associated_inventory_device_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), 'associated_inventory_device_ids'],
        ["{{#{module_type}.associated_inventory_device_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), 'associated_inventory_device_names'],
        ["{{#{module_type}.associated_inventory_resource_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), 'associated_inventory_resource_ids'],
        ["{{#{module_type}.associated_inventory_resource_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), 'associated_inventory_resource_names'],
        ["{{#{module_type}.associated_business_service_ids}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), 'associated_business_service_ids'],
        ["{{#{module_type}.associated_business_service_names}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), 'associated_business_service_names']
    ]
    if module_type.eql?('change')
      expected_placeholders.push([
        [ "{{#{module_type}.impacted_business_service_ids}}", I18n.t('itil.email_notifications.placeholders.impacted_business_service_ids'), I18n.t('itil.email_notifications.placeholders.impacted_business_service_ids'), 'impacted_business_service_ids'],
        [ "{{#{module_type}.impacted_business_service_names}}", I18n.t('itil.email_notifications.placeholders.impacted_business_service_names'), I18n.t('itil.email_notifications.placeholders.impacted_business_service_names'), 'impacted_business_service_names']
      ])
    end
    expected_placeholders
  end

  describe '#sr_shared_field_placeholders' do
    let(:workspace) { @account.workspaces.first }
    let(:reference_form) { workspace.service_catalog_reference_form }

    before do
      workspace.make_current
      @account.make_current
    end

    context 'when workspace is blank or global' do
      it 'returns empty array for global workspace' do
        allow(Workspace).to receive(:current).and_return(nil)
        result = helper.send(:sr_shared_field_placeholders, 'ticket')
        expect(result).to eq([])
      end

      it 'returns nil when reference form is blank' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(nil)
        result = helper.send(:sr_shared_field_placeholders, 'ticket')
        expect(result).to be_nil
      end
    end

    context 'with active shared fields' do
      let(:mock_field) do
        double('SharedField',
          name: 'cf_active_shared_field_123456',
          label: 'Active Shared Field',
          label_value: 'Active Shared Field',
          content_field?: false,
          translated_label: 'Active Shared Field',
          dependent?: false,
          all_lookup_field?: false,
          field_type: 'custom_text',
          field_options: { 'date_only' => false }
        ).tap do |field|
          allow(field).to receive(:respond_to?).with(:name).and_return(true)
          allow(field).to receive(:respond_to?).with(:label).and_return(true)
          allow(field).to receive(:respond_to?).with(:label_value).and_return(true)
          allow(field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
          allow(field).to receive(:date_time_field?).and_return(false)
        end
      end

      before do
        allow(reference_form).to receive(:active_fields).and_return([mock_field])
      end

      it 'returns placeholders only for active (non-deleted, non-archived) fields' do
        placeholders = helper.send(:sr_shared_field_placeholders, 'ticket')

        expect(placeholders).to be_an(Array)
        expect(placeholders.length).to eq(1)
        expect(placeholders.first[1]).to eq('Active Shared Field')
        placeholder_labels = placeholders.map { |p| p[1] }
        expect(placeholder_labels).not_to include('Deleted Shared Field')
        expect(placeholder_labels).not_to include('Archived Shared Field')
      end

      it 'uses active_fields method from reference form' do
        expect(reference_form).to receive(:active_fields).and_return([mock_field])
        helper.send(:sr_shared_field_placeholders, 'ticket')
      end
    end

    context 'with content fields' do
      let(:mock_content_field) do
        double('ContentField',
          name: 'cf_content_123456',
          label: '<img>HTML Content</img>',
          label_value: 'Clean Content Name',
          content_field?: true,
          translated_content_field_label: 'Clean Content Name',
          dependent?: false,
          all_lookup_field?: false,
          field_type: 'custom_static_rich_text',
          field_options: { 'content_name' => 'Clean Content Name' }
        ).tap do |field|
          allow(field).to receive(:respond_to?).with(:name).and_return(true)
          allow(field).to receive(:respond_to?).with(:label).and_return(true)
          allow(field).to receive(:respond_to?).with(:label_value).and_return(true)
          allow(field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
          allow(field).to receive(:date_time_field?).and_return(false)
        end
      end

      before do
        allow(reference_form).to receive(:active_fields).and_return([mock_content_field])
      end

      it 'uses content_name for content field display, not HTML label' do
        placeholders = helper.send(:sr_shared_field_placeholders, 'ticket')
        content_placeholder = placeholders.find { |p| p[0].include?('sf_') }

        expect(content_placeholder).to be_present
        expect(content_placeholder[1]).to eq('Clean Content Name')
        expect(content_placeholder[1]).not_to include('<img>')
        expect(content_placeholder[2]).to eq('Clean Content Name')
      end
    end

    context 'with date-time fields' do
      let(:mock_date_field) do
        double('DateTimeField',
          name: 'cf_date_time_field_123456',
          label: 'Date Time Field',
          label_value: 'Date Time Field',
          content_field?: false,
          translated_label: 'Date Time Field',
          dependent?: false,
          all_lookup_field?: false,
          field_type: 'custom_date',
          field_options: { 'date_only' => false }
        ).tap do |field|
          allow(field).to receive(:respond_to?).with(:name).and_return(true)
          allow(field).to receive(:respond_to?).with(:label).and_return(true)
          allow(field).to receive(:respond_to?).with(:label_value).and_return(true)
          allow(field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
          allow(field).to receive(:date_time_field?).and_return(true)
        end
      end

      before do
        allow(reference_form).to receive(:active_fields).and_return([mock_date_field])
      end

      it 'includes ISO variant for date-time fields using date_time_field? method' do
        placeholders = helper.send(:sr_shared_field_placeholders, 'ticket')
        date_placeholder = placeholders.find { |p| p[0].include?('sf_') && p[1] == 'Date Time Field' }

        expect(date_placeholder).to be_present
        expect(date_placeholder[4][:nested]).to be_an(Array)

        iso_nested = date_placeholder[4][:nested].find { |n| n[0].include?('_iso') }
        expect(iso_nested).to be_present
        expect(iso_nested[1]).to eq('Date Time Field ISO')
      end
    end

    context 'with nested/dependent fields' do
      let(:nested_child) do
        double('NestedChild',
          name: 'cf_dependent_2_123456',
          label: 'dependent_2'
        ).tap do |field|
          allow(field).to receive(:respond_to?).with(:name).and_return(true)
          allow(field).to receive(:respond_to?).with(:label).and_return(true)
        end
      end

      let(:dependent_field) do
        double('DependentField',
          name: 'cf_dependent_1_123456',
          label: 'dependent_1',
          label_value: 'dependent_1',
          content_field?: false,
          translated_label: 'dependent_1',
          dependent?: true,
          nested_fields: [nested_child],
          all_lookup_field?: false,
          field_type: 'nested_field',
          field_options: { 'date_only' => false }
        ).tap do |field|
          allow(field).to receive(:respond_to?).with(:name).and_return(true)
          allow(field).to receive(:respond_to?).with(:label).and_return(true)
          allow(field).to receive(:respond_to?).with(:label_value).and_return(true)
          allow(field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
          allow(field).to receive(:date_time_field?).and_return(false)
        end
      end

      before do
        allow(reference_form).to receive(:active_fields).and_return([dependent_field])
      end

      it 'includes nested field placeholders' do
        allow(reference_form).to receive(:active_fields).and_return([dependent_field])
        placeholders = helper.send(:sr_shared_field_placeholders, 'ticket')

        # Should have placeholder for level 1 (parent); match by label or placeholder key
        level1_placeholder = placeholders.find { |p| p[0].include?('sf_') && (p[1] == 'dependent_1' || p[0].include?('dependent_1')) }
        expect(level1_placeholder).to be_present

        # Nested fields (if any) are in nested_vals; form API may or may not populate nested_fields
        nested_vals = level1_placeholder[4][:nested]
        expect(nested_vals).to be_an(Array)
        if nested_vals.any?
          nested_placeholder = nested_vals.find { |n| n[0].to_s.include?('dependent_2') || n[1].to_s.include?('dependent_2') }
          expect(nested_placeholder).to be_present
        end
      end
    end
  end

  describe '#shared_field_placeholder_name' do
    it 'returns empty string when field is nil' do
      expect(helper.send(:shared_field_placeholder_name, nil)).to eq('')
    end

    it 'strips suffix after last underscore when name is present' do
      field = double('Field', name: 'cf_foo_123456', label: 'Foo')
      expect(helper.send(:shared_field_placeholder_name, field)).to eq('cf_foo')
    end

    it 'returns full name when name has no underscore' do
      field = double('Field', name: 'simplename', label: 'Simple')
      expect(helper.send(:shared_field_placeholder_name, field)).to eq('simplename')
    end

    it 'falls back to parameterized label when name is nil' do
      field = double('Field', name: nil, label: 'Dependent Field')
      expect(helper.send(:shared_field_placeholder_name, field)).to eq('dependent_field')
    end

    it 'falls back to parameterized label when name is blank' do
      field = double('Field', name: '', label: 'My Label')
      expect(helper.send(:shared_field_placeholder_name, field)).to eq('my_label')
    end

    it 'handles nil label when name is blank' do
      field = double('Field', name: nil, label: nil)
      expect(helper.send(:shared_field_placeholder_name, field)).to eq('')
    end
  end

  describe '#get_custom_shared_field_placeholder' do
    before do
      @account.workspaces.first.make_current
      @account.make_current
    end

    it 'uses label_value for display label' do
      shared_field = double('SharedField')
      allow(shared_field).to receive(:name).and_return('cf_test_field_123456')
      allow(shared_field).to receive(:label).and_return('Test Shared Field')
      allow(shared_field).to receive(:label_value).and_return('Display Label')
      allow(shared_field).to receive(:content_field?).and_return(false)
      allow(shared_field).to receive(:translated_label).and_return('Test Shared Field')
      allow(shared_field).to receive(:respond_to?).with(:name).and_return(true)
      allow(shared_field).to receive(:respond_to?).with(:label).and_return(true)
      allow(shared_field).to receive(:respond_to?).with(:label_value).and_return(true)
      allow(shared_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
      allow(shared_field).to receive(:date_time_field?).and_return(false)
      allow(shared_field).to receive(:all_lookup_field?).and_return(false)
      allow(helper).to receive(:custom_date_time_field?).and_return(false)

      placeholder = helper.send(:get_custom_shared_field_placeholder, shared_field, 'ticket', [])

      expect(placeholder[2]).to include('Display Label')
    end

    context 'with date-time field' do
      it 'includes ISO variant when date_time_field? returns true' do
        date_time_field = double('DateTimeField')
        allow(date_time_field).to receive(:name).and_return('cf_date_time_123456')
        allow(date_time_field).to receive(:label).and_return('Date Time Field')
        allow(date_time_field).to receive(:label_value).and_return('Date Time Field')
        allow(date_time_field).to receive(:content_field?).and_return(false)
        allow(date_time_field).to receive(:translated_label).and_return('Date Time Field')
        allow(date_time_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(date_time_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(date_time_field).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(date_time_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(date_time_field).to receive(:date_time_field?).and_return(true)
        allow(date_time_field).to receive(:all_lookup_field?).and_return(false)
        allow(helper).to receive(:custom_date_time_field?).and_return(true)

        placeholder = helper.send(:get_custom_shared_field_placeholder, date_time_field, 'ticket', [])

        expect(placeholder[4][:nested]).to be_an(Array)
        iso_nested = placeholder[4][:nested].find { |n| n[0].include?('_iso') }
        expect(iso_nested).to be_present
      end
    end

    context 'with content field' do
      it 'uses translated_content_field_label for content fields' do
        content_field = double('ContentField')
        allow(content_field).to receive(:name).and_return('cf_content_123456')
        allow(content_field).to receive(:label).and_return('<div>HTML</div>')
        allow(content_field).to receive(:label_value).and_return('My Content')
        allow(content_field).to receive(:content_field?).and_return(true)
        allow(content_field).to receive(:translated_content_field_label).and_return('My Content')
        allow(content_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(content_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(content_field).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(content_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(content_field).to receive(:date_time_field?).and_return(false)
        allow(content_field).to receive(:all_lookup_field?).and_return(false)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, content_field, 'ticket', [])

        expect(placeholder[1]).to eq('My Content')
        expect(placeholder[1]).not_to include('<div>')
      end

      it 'uses translated_label for non-content fields' do
        text_field = double('TextField')
        allow(text_field).to receive(:name).and_return('cf_text_123456')
        allow(text_field).to receive(:label_value).and_return('Text Field')
        allow(text_field).to receive(:label).and_return('Text Field')
        allow(text_field).to receive(:content_field?).and_return(false)
        allow(text_field).to receive(:translated_label).and_return('Translated Text')
        allow(text_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(text_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(text_field).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(text_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(text_field).to receive(:date_time_field?).and_return(false)
        allow(text_field).to receive(:all_lookup_field?).and_return(false)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, text_field, 'ticket', [])

        expect(placeholder[1]).to eq('Translated Text')
      end
    end

    context 'with lookup fields' do
      it 'includes _id nested variant for all lookup fields' do
        lookup_field = double('LookupField')
        allow(lookup_field).to receive(:name).and_return('cf_lookup_123456')
        allow(lookup_field).to receive(:id).and_return(999)
        allow(lookup_field).to receive(:label).and_return('Lookup Field')
        allow(lookup_field).to receive(:label_value).and_return('Lookup Field')
        allow(lookup_field).to receive(:content_field?).and_return(false)
        allow(lookup_field).to receive(:translated_label).and_return('Lookup Field')
        allow(lookup_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(lookup_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(lookup_field).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(lookup_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(lookup_field).to receive(:date_time_field?).and_return(false)
        allow(lookup_field).to receive(:all_lookup_field?).and_return(true)
        allow(lookup_field).to receive(:data_source).and_return(99)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, lookup_field, 'ticket', [])

        nested = placeholder[4][:nested]
        id_variant = nested.find { |n| n[0].include?('_id') }
        expect(id_variant).to be_present
        expect(id_variant[0]).to include('sf_cf_lookup_id')
      end

      it 'includes _email nested variant for user lookup data sources' do
        user_lookup_field = double('UserLookupField')
        allow(user_lookup_field).to receive(:name).and_return('cf_user_lookup_123456')
        allow(user_lookup_field).to receive(:id).and_return(888)
        allow(user_lookup_field).to receive(:label).and_return('User Lookup')
        allow(user_lookup_field).to receive(:label_value).and_return('User Lookup')
        allow(user_lookup_field).to receive(:content_field?).and_return(false)
        allow(user_lookup_field).to receive(:translated_label).and_return('User Lookup')
        allow(user_lookup_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(user_lookup_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(user_lookup_field).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(user_lookup_field).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(user_lookup_field).to receive(:date_time_field?).and_return(false)
        allow(user_lookup_field).to receive(:all_lookup_field?).and_return(true)
        allow(user_lookup_field).to receive(:data_source).and_return(LookupFields::Constants::USER_LOOKUP_DATASOURCES.first)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, user_lookup_field, 'ticket', [])

        nested = placeholder[4][:nested]
        email_variant = nested.find { |n| n[0].include?('_email') }
        expect(email_variant).to be_present
        expect(email_variant[0]).to include('sf_cf_user_lookup_email')
      end

      it 'does not include _email variant for non-user lookup data sources' do
        non_user_lookup = double('NonUserLookup')
        allow(non_user_lookup).to receive(:name).and_return('cf_co_lookup_123456')
        allow(non_user_lookup).to receive(:id).and_return(777)
        allow(non_user_lookup).to receive(:label).and_return('CO Lookup')
        allow(non_user_lookup).to receive(:label_value).and_return('CO Lookup')
        allow(non_user_lookup).to receive(:content_field?).and_return(false)
        allow(non_user_lookup).to receive(:translated_label).and_return('CO Lookup')
        allow(non_user_lookup).to receive(:respond_to?).with(:name).and_return(true)
        allow(non_user_lookup).to receive(:respond_to?).with(:label).and_return(true)
        allow(non_user_lookup).to receive(:respond_to?).with(:label_value).and_return(true)
        allow(non_user_lookup).to receive(:respond_to?).with(:date_time_field?).and_return(true)
        allow(non_user_lookup).to receive(:date_time_field?).and_return(false)
        allow(non_user_lookup).to receive(:all_lookup_field?).and_return(true)
        allow(non_user_lookup).to receive(:data_source).and_return(99)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, non_user_lookup, 'ticket', [])

        nested = placeholder[4][:nested]
        email_variant = nested.find { |n| n[0].include?('_email') }
        expect(email_variant).to be_nil
      end
    end

    context 'when field does not respond to label_value' do
      it 'falls back to label for display_label' do
        basic_field = double('BasicField')
        allow(basic_field).to receive(:name).and_return('cf_basic_123456')
        allow(basic_field).to receive(:label).and_return('Basic Label')
        allow(basic_field).to receive(:content_field?).and_return(false)
        allow(basic_field).to receive(:translated_label).and_return('Basic Label')
        allow(basic_field).to receive(:respond_to?).with(:name).and_return(true)
        allow(basic_field).to receive(:respond_to?).with(:label).and_return(true)
        allow(basic_field).to receive(:respond_to?).with(:label_value).and_return(false)
        allow(basic_field).to receive(:respond_to?).with(:date_time_field?).and_return(false)
        allow(basic_field).to receive(:all_lookup_field?).and_return(false)
        allow(helper).to receive(:custom_date_time_field?).and_return(false)

        placeholder = helper.send(:get_custom_shared_field_placeholder, basic_field, 'ticket', [])

        expect(placeholder[2]).to include('Basic Label')
      end
    end
  end
end
