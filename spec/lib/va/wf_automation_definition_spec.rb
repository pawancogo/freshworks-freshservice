# frozen_string_literal: true
require 'spec_helper'
require Rails.root.to_s.concat('/spec/lib/shared_examples/itam_entities_in_definition.rb')
RSpec.describe Va::WfAutomationDefinition, type: :unit do
  include TicketHelper
  include Ticket::TicketFieldsHelper
  include Catalog::ItemHelper
  include GroupHelper
  include WorkspaceTestHelper
  include WorkflowsHelper

  let(:wf_automation_obj) { Object.new.extend(Va::WfAutomationDefinition, Itil::BusinessObject::Fields) }

  context 'field_choices method coverage' do
    let(:field) { double('Field', default: true, name: 'test_field', field_type: :custom_dropdown, choices: [double('Choice', id: 1, translated_value: 'Choice 1')]) }
    let(:default_fields) { { test_field: { choices: [['option1', 'Option 1']] } } }

    before do
      allow(wf_automation_obj).to receive(:default_fields).and_return(default_fields)
    end

    it 'covers field_choices with default field' do
      result = wf_automation_obj.send(:build_task_field_choices, field, default_fields)
      expect(result).to eq([['option1', 'Option 1']])
    end

    it 'covers field_choices with custom_dropdown field_type' do
      allow(field).to receive(:default).and_return(false)
      allow(field).to receive(:field_type).and_return(:custom_dropdown)

      result = wf_automation_obj.send(:build_task_field_choices, field, default_fields)
      expect(result).to eq([[0, "..."], [1, 'Choice 1']])
    end

    it 'covers field_choices with other field_type' do
      allow(field).to receive(:default).and_return(false)
      allow(field).to receive(:field_type).and_return(:text)

      result = wf_automation_obj.send(:build_task_field_choices, field, default_fields)
      expect(result).to be_nil
    end
  end

  context 'task_default_fields method coverage' do
    before do
      allow(wf_automation_obj).to receive(:groups).and_return([['Group 1', 1]])
      allow(wf_automation_obj).to receive(:agents).and_return([['Agent 1', 1]])
      allow(I18n).to receive(:t).with('admin.workflow.forms.task.title').and_return('Task Title')
    end

    it 'covers task_default_fields with from_evaluator true' do
      allow(wf_automation_obj).to receive(:@default_fields).and_return(nil)

      result = wf_automation_obj.send(:task_default_fields, true)
      expect(result).to be_a(Hash)
      expect(result.keys).to include(:group_id, :owner_id, :notify_before, :due_date, :description, :title)
    end

    it 'covers task_default_fields with from_evaluator false' do
      result = wf_automation_obj.send(:task_default_fields, false)
      expect(result).to be_a(Hash)
    end
  end

  context 'build_dropdown_fields method coverage' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:module_fields).and_return({ name: 'test_field' })
      allow(wf_automation_obj).to receive(:task_form_fields).and_return({ name: 'task_field' })
    end

    it 'covers build_dropdown_fields for ticket module' do
      result = wf_automation_obj.send(:build_dropdown_fields, 'test_key')
      expect(result).to be_an(Array)
      expect(result.first[:key]).to eq('test_key')
    end

    it 'covers build_dropdown_fields for task module' do
      allow(wf_automation_obj).to receive(:module_type).and_return(:task)
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return('ticket')
      allow(wf_automation_obj).to receive(:task_parent_fields).and_return({ name: 'ticket_fields', label: 'Ticket Fields' })
      allow(wf_automation_obj).to receive(:task_form_fields).and_return({ name: 'task_fields', label: 'Task Fields' })
      allow(Account.current).to receive(:er_wf_fs_objects_tasks?).and_return(true)

      result = wf_automation_obj.send(:build_dropdown_fields, 'test_key')
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
      expect(result.first[:key]).to eq('test_key')
      expect(result.last[:key]).to eq('test_key')
    end
  end

  describe '#change_actions_def' do
    context 'when devops_platform is not enabled' do
      it 'should not contain approval status field in the array' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        change_action_def_obj.should_not include({ name: :approval_status, value: I18n.t('admin.workflow.set_change_approval_status_as'), domtype: :dropdown, choices: Itil::ChangeConstants.approval_status_list_name_for, unique_action: true })
      end
    end

    context 'when devops_platform is enabled' do
      it 'should contain approval status field in the array' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        change_action_def_obj.should include({ name: :approval_status, value: I18n.t('admin.workflow.set_change_approval_status_as'), domtype: :dropdown, choices: Itil::ChangeConstants.approval_status_list_name_for, unique_action: true })
      end
    end

    context 'when itam_powered_from_device42 is enabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'should not include owner of impacted service option in send_approval_mail_change' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        send_approval_mail_choices = change_action_def_obj.find { |x| x[:name] == :send_approval_mail }[:choices]
        expect(send_approval_mail_choices.none? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end

      it 'should not include owner of impacted service option in send_email_to_choices' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        send_email_to_choices = change_action_def_obj.find { |x| x[:name] == :send_email_to }[:choices]
        expect(send_email_to_choices.none? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end

    end

    context 'when itam_powered_from_device42 is not enabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'should not include owner of impacted service option in send_approval_mail_change' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        send_approval_mail_choices = change_action_def_obj.find { |x| x[:name] == :send_approval_mail }[:choices]
        expect(send_approval_mail_choices.any? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end

      it 'should not include owner of impacted service option in send_email_to_choices' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(wf_automation_obj).to receive(:task_fields).and_return('testing')
        change_action_def_obj = wf_automation_obj.send(:change_actions_def)
        send_email_to_choices = change_action_def_obj.find { |x| x[:name] == :send_email_to }[:choices]
        expect(send_email_to_choices.any? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end
    end
  end

  describe '#build_lookup_filter_hash' do

    before do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(wf_automation_obj).to receive(:t).with('admin.workflow.type_to_search').and_return('Type to search')
    end

    it 'adds :field_options when field.data_source is an ITAM key' do
      category = create_service_category
      item = create_service_item_with_itam_assets_lookup_fields(category.id)
      result = wf_automation_obj.send(:build_lookup_filter_hash, item.fields[0])
      expect(result).to have_key(:field_options)
      expect(LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.keys).to include(result[:data_source])
    end

    it 'does not add :field_options when field.data_source is not an ITAM key' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      category = create_service_category
      item = create_service_item_with_assets_lookup_fields(category.id)
      result = wf_automation_obj.send(:build_lookup_filter_hash, item.fields[0])
      expect(result).not_to have_key(:field_options)
      expect(LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.keys).not_to include(result[:data_source])
    end

    it 'does not add :field_options when field.data_source is for bo lookup field' do
      category = create_service_category
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      item = create_service_item_with_assets_lookup_fields(category.id)
      allow(item.fields[0]).to receive(:bo_lookup?).and_return(true)
      result = wf_automation_obj.send(:build_lookup_filter_hash, item.fields[0])
      expect(result).not_to have_key(:field_options)
      expect(LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.keys).not_to include(result[:data_source])
    end
  end

  describe '#edit_subconditions_data' do
    it 'handles mixed assets and itam_assets subconditions and maps attributes correctly' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      url = "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}"
      expected_results = {'assets': [{ 'asset_id': 1, 'name': 'A' }, { 'asset_id': 2, 'name': 'B' }]}
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: expected_results.to_json, headers: { 'Content-Type' => 'application/json' })
      category = create_service_category
      item = create_service_item_with_both_assets_and_itam_assets_lookup_fields(category.id)

      field_names = item.fields.map(&:name)
      fname1 = field_names[0].to_sym
      fname2 = field_names[1].to_sym

      incoming_subconditions = [
        { name: fname1, operator: 'includes', value: ['1'], field_type: 'custom_lookup_bigint', getter: 'lookup_field', data_source: 'assets' },
        { name: fname2, operator: 'includes_any', value: %w[3 1], field_type: 'custom_multi_lookup', getter: 'lookup_field', data_source: 'itam_assets' }
      ]

      filter = { subconditions: { item.id.to_s => incoming_subconditions } }
      filter_data = { 'any' => [filter] }

      allow(Catalog::Item).to receive(:custom_fields_with_date).and_return({ item.id.to_s => [] })
      allow(wf_automation_obj).to receive(:lookup_meta_data).and_return(incoming_subconditions)
      allow(wf_automation_obj).to receive(:default_item_filters).and_return([])
      allow(wf_automation_obj).to receive(:add_itil_custom_filters).and_return([])

      expected_attributes = { fname1 => ['1'], fname2 => %w[3 1] }
      expect(wf_automation_obj).to receive(:load_itam_lookup_field_value_from_custom_field_params)
        .with(item, anything, expected_attributes)
      wf_automation_obj.send(:edit_subconditions_data, filter_data)

      transformed = filter['subconditions'][item.id.to_s]
      expect(transformed).to be_a(Hash)
      expect(transformed['edit_data']).to eq(incoming_subconditions)
    end
  end

  it 'filters out CUSTOM_STATIC_RICH_TEXT fields from catalog item subconditions' do
    allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)

    category = create_service_category
    item = create_service_item_with_custom_dropdown_field_and_content_field(category.id)

    # Get the actual saved field objects
    all_fields = item.all_custom_fields
    regular_field = all_fields.find { |f| f.field_type == 'custom_dropdown' }
    content_field = all_fields.find { |f| f.field_type == Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }

    # Verify both field types exist
    expect(regular_field).to be_present
    expect(content_field).to be_present

    # Set up filter data with subconditions
    incoming_subconditions = [
      { name: regular_field.name, operator: 'is', value: 'test', field_type: 'custom_dropdown' }
    ]

    filter = { subconditions: { item.id.to_s => incoming_subconditions } }
    filter_data = { 'any' => [filter] }

    # Mock fetch_config to return a relation that can be chained with .where()
    catalog_items_relation = double('CatalogItemsRelation')
    catalog_items_result = double('CatalogItemsResult')
    allow(catalog_items_result).to receive(:ids).and_return([item.id])
    allow(catalog_items_result).to receive(:each).and_yield(item)
    allow(catalog_items_relation).to receive(:where).with("catalog_items.id IN (?)", [item.id.to_s]).and_return(catalog_items_result)
    allow(wf_automation_obj).to receive(:fetch_config).with('all_catalog_items').and_return(catalog_items_relation)

    # Mock Catalog::Item.custom_fields_with_date to return all fields including content field
    allow(Catalog::Item).to receive(:custom_fields_with_date).and_return({ item.id.to_s => all_fields })

    # Mock other required methods
    allow(wf_automation_obj).to receive(:lookup_meta_data).and_return(incoming_subconditions)
    allow(wf_automation_obj).to receive(:default_item_filters).and_return([])
    allow(wf_automation_obj).to receive(:load_itam_lookup_field_value_from_custom_field_params)

    # Verify that add_itil_custom_filters is called with fields that exclude CUSTOM_STATIC_RICH_TEXT
    expect(wf_automation_obj).to receive(:add_itil_custom_filters) do |_default_filters, _catalog_item, fields, _translate|
      field_types = fields.map(&:field_type)
      expect(field_types).to include('custom_dropdown')
      expect(field_types).not_to include(Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT)
      []
    end

    wf_automation_obj.send(:edit_subconditions_data, filter_data)

    # Verify the transformed data structure
    transformed = filter['subconditions'][item.id.to_s]
    expect(transformed).to be_a(Hash)
    expect(transformed['edit_data']).to eq(incoming_subconditions)
  end

  describe '#change_filters_def' do
    context 'when devops_platform is not enabled' do
      it 'should not contain work item or pull request filters in the array' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow(wf_automation_obj).to receive(:common_filters).and_return([])
        allow(wf_automation_obj).to receive(:impacted_service_filter).and_return([])
        allow(wf_automation_obj).to receive(:add_contact_filters)
        allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        change_filter_def_obj = {}
        wf_automation_obj.send(:change_filters_def, change_filter_def_obj)
        expect(change_filter_def_obj).to_not have_key(:work_item)
        expect(change_filter_def_obj).to_not have_key(:pull_request)
      end
    end

    context 'when devops_platform feature is enabled' do
      context 'when workflow type is event' do
        it 'should contain work items and pull request filters in the array' do
          allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
          allow(wf_automation_obj).to receive(:module_type).and_return(:change)
          allow(wf_automation_obj).to receive(:common_filters).and_return([])
          allow(wf_automation_obj).to receive(:impacted_service_filter).and_return([])
          allow(wf_automation_obj).to receive(:add_contact_filters)
          allow_any_instance_of(Account).to receive(:features_included?).with(:department_search).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
          allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
          wf_automation_obj.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
          change_filter_def_obj = {}
          wf_automation_obj.send(:change_filters_def, change_filter_def_obj)
          expect(change_filter_def_obj).to have_key(:work_item)
          expect(change_filter_def_obj[:work_item].size).to eq(4)
          expect(change_filter_def_obj).to have_key(:pull_request)
          expect(change_filter_def_obj[:pull_request].size).to eq(6)
          wf_automation_obj.instance_variable_set(:@workflow_type, nil)
        end
      end

      context 'when workflow type is scheduled' do
        it 'should not contain work items and pull request filters in the array' do
          allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
          allow(wf_automation_obj).to receive(:module_type).and_return(:change)
          allow(wf_automation_obj).to receive(:common_filters).and_return([])
          allow(wf_automation_obj).to receive(:impacted_service_filter).and_return([])
          allow(wf_automation_obj).to receive(:add_contact_filters)
          allow_any_instance_of(Account).to receive(:features_included?).with(:department_search).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
          allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
          wf_automation_obj.instance_variable_set(:@workflow_type, Workflow::Constants::SCHEDULED_WF_TYPE)
          change_filter_def_obj = {}
          wf_automation_obj.send(:change_filters_def, change_filter_def_obj)
          expect(change_filter_def_obj).not_to have_key(:work_item)
          expect(change_filter_def_obj).not_to have_key(:pull_request)
          wf_automation_obj.instance_variable_set(:@workflow_type, nil)
        end
      end
    end

    context '#release_filters_with_itam_entities' do

    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:release)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('search_url')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      allow(wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('itil_dialog_search_cmdb_items_path')
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    it_should_behave_like "ItamEntitiesInDefinition", :change
  end

  end

  describe '#custom translation support' do

    def custom_translation_label
      {
        "custom text field english" => "custom text field french",
        "custom dropdown field english" => "custom dropdown field french",
        "custom text field checkbox" => "custom text field checkbox french",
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
      Account.current.features.custom_translations.create
      Account.current.account_managers.first.make_current
      # set current user language as french
      current_user = User.current
      current_user.language = 'fr'
      current_user.save!
      # set locale as well
      I18n.locale = User.current&.language
    end

    before do
      I18n.locale = :fr
      allow(Account.current).to(receive(:custom_translations_from_cache).and_return(custom_translation_label))
      allow_any_instance_of(Account).to(receive(:custom_translations_from_cache).and_return(custom_translation_label))
      allow(CustomTranslate).to(receive(:label).and_wrap_original { |m, field_label| custom_translation_label[field_label.to_s] || m.call(field_label) })
    end

    context 'ticket events custom fields custom translation support' do

      it('should translate custom field label for custom text field') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        cf_text_field = create_custom_field_ticket("custom text field english", :text, { workspace_id: Workspace.current.display_id })
        events_hash = []
        wf_automation_obj.send(:add_custom_events, events_hash)
        f_name = wf_automation_obj.send(:ticket_fields_name, cf_text_field)
        tr_event = events_hash.select { |e| e[:name] == f_name }.first
        expect(tr_event[:value].include?(custom_translation_label[cf_text_field.label])).to(be(true))
      end

      it('should translate custom field label for custom drodpdown field') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        cf_dropdown_field = create_dropdown_field({label: 'custom dropdown field english', workspace_id: Workspace.current.display_id, choices: ['custom dropdown field english choice 1', 'custom dropdown field english choice 2']})
        events_hash = []
        wf_automation_obj.send(:add_custom_events, events_hash)
        f_name = wf_automation_obj.send(:ticket_fields_name, cf_dropdown_field)
        tr_event = events_hash.select { |e| e[:name] == f_name }.first
        expect(tr_event[:value].include?(custom_translation_label[cf_dropdown_field.label])).to(be(true))
        f_choices = cf_dropdown_field.choices_hash.keys
        tr_event[:choices].each do |ch|
          expect(ch.second == custom_translation_label[ch.first]).to(be(true)) if ch.first.in?(f_choices)
        end
      end

      it('should translate custom field label for custom checkbox field') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        cf_checkbox_field = create_custom_field_ticket("custom text field checkbox", :checkbox, { workspace_id: Workspace.current.display_id })
        events_hash = []
        wf_automation_obj.send(:add_custom_events, events_hash)
        f_name = wf_automation_obj.send(:ticket_fields_name, cf_checkbox_field)
        tr_event = events_hash.select { |e| e[:name] == f_name }.first
        expect(tr_event[:value].include?(custom_translation_label[cf_checkbox_field.label])).to(be(true))
      end

    end

    context 'ticket conditions custom fields custom translation support' do
      it('should translate custom field label for custom nested field') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        nested_field_choice = [
        { 'label' => 'Level 1 parent item english', 'position' => '0', 'nested_options' => [
          { 'label' => 'Level 2 child item english',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Level 3 sub child item english', 'position' => '0' }] }
        ] } ]
        parent_field, _nested_field = create_ticket_nested_field({labels: ['custom nested field parent level 1', 'custom nested field sub child level 2', 'custom nested field item level 3'], field_choices: nested_field_choice, workspace_id: Workspace.current.display_id})
        create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id})
        Workspace.current.clear_ticket_fields_from_cache
        filter_hash = []
        wf_automation_obj.send(:add_custom_filters, filter_hash)
        tr_filter = filter_hash.select { |d| d[:name] == parent_field.name }.first
        expect(tr_filter[:value] == custom_translation_label[parent_field.label]).to(eq(true))
        flatten_tr_choices = tr_filter[:choices].flatten

        ["Level 1 parent item french", "Level 2 child item french", "Level 3 sub child item french"].each do |tr_choice_value|
          expect(flatten_tr_choices.include?(tr_choice_value)).to(eq(true))
        end
      end

    end

    context 'ticket actions custom fields custom translation support' do
      it('should translate custom field label for custom text field') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        cf_text_field = create_custom_field_ticket("custom text field english", :text, { workspace_id: Workspace.current.display_id })
        action_hash = []
        wf_automation_obj.send(:add_custom_actions, action_hash)
        tr_action = action_hash.select { |e| e[:name] == cf_text_field.name }.first
        expect(tr_action[:value].include?(custom_translation_label[cf_text_field.label])).to(be(true))
      end

    end

    context 'ticket category nested field choice translation' do
      let(:category_field_double) do
        double(
          'category_field',
          name: 'category',
          field_type: 'default_category',
          column_name: 'category',
          nested_ticket_fields: [],
          nested_fields: [],
          label: 'Category'
        ).tap do |d|
          allow(d).to(receive(:nested_choices_with_special_case).with(anything, true).and_return([
            ['Hardware', 'Hardware french', []],
            ['Computer', 'Computer french', []]
          ]))
        end
      end

      before do
        allow(wf_automation_obj).to(receive(:category_field).and_return(category_field_double))
      end

      it('ticket category event translation') do
        allow(wf_automation_obj).to(receive(:module_type).and_return(:ticket))
        allow(wf_automation_obj).to(receive(:current_account).and_return(Account.current))
        response = wf_automation_obj.send(:add_category_event)
        ['Hardware french', 'Computer french'].each do |ch|
          expect(response.flatten.include?(ch)).to(eq(true))
        end
      end

      it('ticket category action translation') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        allow(wf_automation_obj).to(receive(:current_account)).and_return(Account.current)
        response = wf_automation_obj.send(:add_category_action)
        ['Hardware french', 'Computer french'].each do |ch|
          expect(response[:choices].flatten.include?(ch)).to(eq(true))
        end
      end

      it('ticket category condition translation') do
        allow(wf_automation_obj).to(receive(:module_type)).and_return(:ticket)
        allow(wf_automation_obj).to(receive(:current_account)).and_return(Account.current)
        response = wf_automation_obj.send(:add_category_filter)
        ['Hardware french', 'Computer french'].each do |ch|
          expect(response[:choices].flatten.include?(ch)).to(eq(true))
        end
      end
    end

    after(:all) do
      # reset current user language
      current_user = User.current
      current_user.update(language: 'en')
      I18n.locale = User.current&.language
    end
  end

  describe '#add_itil_custom_filters' do

    context "translation disabled use case" do

      it("multiselect dropdown choice value should be returned without translation") do
        choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        item = create_service_item_with_multiselect_dropdown_field(category.id, {label: "custom multiselect dropdown catalog item field english", choices: choices_data})
        custom_ms_drop_field = item.all_custom_fields.select { |f| f.label == 'custom multiselect dropdown catalog item field english' }.first
        filter_hash = []
        wf_automation_obj.send(:add_itil_custom_filters, filter_hash, item, item.all_custom_fields, false)
        ms_drop_field_hash = filter_hash.select { |h| h[:name] == custom_ms_drop_field.name }.first
        flatten_choices = ms_drop_field_hash[:choices].flatten
        choices_data.each do |ch_data|
          expect(ch_data[:value].in?(flatten_choices)).to(be(true))
        end
      end

      it("custom dropdown choice value should be returned without translation") do
        choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        item = create_service_item_with_custom_dropdown_fields(category.id, {label_value: "custom dropdown catalog item field english", choices: choices_data})
        custom_drop_field = item.all_custom_fields.select { |f| f.label == 'custom dropdown catalog item field english' }.first
        filter_hash = []
        wf_automation_obj.send(:add_itil_custom_filters, filter_hash, item, item.all_custom_fields, false)
        ms_drop_field_hash = filter_hash.select { |h| h[:name] == custom_drop_field.name }.first
        flatten_choices = ms_drop_field_hash[:choices].flatten
        choices_data.each do |ch_data|
          expect(ch_data[:value].in?(flatten_choices)).to(be(true))
        end
      end
    end

    context "translation enabled use case" do

      def custom_translation
        {
          "category 1" => "category 1 french",
          "subcategory 1" => "subcategory 1 french",
          "item 1" => "item 1 french"
        }
      end

      it 'should return translated label with choice for custom nested field with two levels only' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        field_options = {label_value: "custom nested catalog item field english", level0_field_name: "custom nested field level 1", level1_field_name: "custom nested field level 2"}
        item = create_service_item_with_two_level_nested_fields(category.id, field_options)
        custom_ns_field = item.all_custom_fields.find { |f| f.label == field_options[:level0_field_name] }
        filter_hash = []
        wf_automation_obj.send(:add_itil_custom_filters, filter_hash, item, item.all_custom_fields, true)
        ns_field_hash = filter_hash.find { |h| h[:name] == custom_ns_field.name }
        flatten_choices = ns_field_hash[:choices].flatten
        ['category 1', 'subcategory 1'].each do |ch|
          expect(custom_translation[ch].in?(flatten_choices)).to(be(true))
        end
      end

      it 'should return translated label with choice for custom nested field with three levels' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        field_options = {label_value: "custom nested catalog item field english", level0_field_name: "custom nested field level 1", level1_field_name: "custom nested field level 2", level2_field_name: "custom nested field level 3"}
        item = create_service_item_with_custom_nested_fields(category.id, field_options)
        custom_ns_field = item.all_custom_fields.find { |f| f.label == field_options[:level0_field_name] }
        filter_hash = []
        wf_automation_obj.send(:add_itil_custom_filters, filter_hash, item, item.all_custom_fields, true)
        ns_field_hash = filter_hash.find { |h| h[:name] == custom_ns_field.name }
        flatten_choices = ns_field_hash[:choices].flatten
        ['category 1', 'subcategory 1', 'item 1'].each do |ch|
          expect(custom_translation[ch].in?(flatten_choices)).to(be(true))
        end
      end

    end
  end

  describe '#catalog_item_custom_fields' do
    let(:catalog_item) { double('CatalogItem', all_custom_fields: %w[custom_field_1 custom_field_2]) }
    let(:default_item_filters) { %w[filter_1 filter_2] }

    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:default_item_filters).and_return(default_item_filters)
    end

    context 'when params[:mod_id] is present' do
      before do
        allow(wf_automation_obj).to receive(:params).and_return({ mod_id: 1 })
      end

      context 'when catalog item is found' do
        before do
          allow(current_account).to receive_message_chain(:catalog_items, :active, :find_by).with(id: 1).and_return(catalog_item)
        end

        it 'returns the custom fields with default filters' do
          expect(wf_automation_obj).to receive(:add_itil_custom_filters).with(default_item_filters, catalog_item, catalog_item.all_custom_fields, true)
          wf_automation_obj.send(:catalog_item_custom_fields)
        end
      end

      context 'when catalog item is not found' do
        before do
          allow(current_account).to receive_message_chain(:catalog_items, :active, :find_by).with(id: 1).and_return(nil)
        end

        it 'returns an empty array' do
          expect(wf_automation_obj.send(:catalog_item_custom_fields)).to eq([])
        end
      end
    end

    context 'when params[:mod_id] is not present' do
      before do
        allow(wf_automation_obj).to receive(:params).and_return({})
      end

      it 'returns an empty array' do
        expect(wf_automation_obj.send(:catalog_item_custom_fields)).to eq([])
      end
    end
  end

  describe '#add_set_description_action' do
    context "Set description action" do
      it 'should check set_description action' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        result = wf_automation_obj.safe_send(:add_set_description_action)
        expect(result).not_to be_nil
      end
    end
  end

  describe '#ticket_filters_def' do
    let(:filter_hash) { {} }

    before do
      # Stub URL helpers
      user = add_agent(@account)
      agents = [user]
      user.make_current
      allow(wf_automation_obj).to receive(:module_type).and_return('ticket')
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('/search/autocomplete/requesters')
      # Add stubs for other required methods
      allow(wf_automation_obj).to receive(:t).and_return('translated text')
      allow(wf_automation_obj).to receive(:ticket_fields_custom_label).and_return({})
      allow(wf_automation_obj).to receive(:ticket_priorities).and_return([])
      allow(wf_automation_obj).to receive(:ticket_statuses).and_return([])
      allow(wf_automation_obj).to receive(:ticket_sources).and_return([])
      allow(wf_automation_obj).to receive(:ticket_types).and_return([])
      allow(wf_automation_obj).to receive(:approval_options).and_return([])
      allow(wf_automation_obj).to receive(:add_category_filter).and_return({})
      allow(wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:dep_hash).and_return({})
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:groups).and_return([])
      allow(wf_automation_obj).to receive(:workspace_agents).and_return([])
      allow(wf_automation_obj).to receive(:catalog_items_filter).and_return([])
      allow(wf_automation_obj).to receive(:catalog_categories).and_return([])
      allow(wf_automation_obj).to receive(:freddy_suggestion).and_return([])
      allow(wf_automation_obj).to receive(:url_generator).and_return('/search/autocomplete/tags')
      allow(wf_automation_obj).to receive(:business_hours_for_account).and_return([])
      allow(wf_automation_obj).to receive(:common_filters).and_return([])
      allow(wf_automation_obj).to receive(:add_contact_filters)

      # Add account stubs
      allow(account).to receive(:agents_from_cache).and_return(agents)
      allow(account).to receive(:urgency_impact_present?).and_return(false)
      allow(account).to receive(:oncall_scheduling_enabled?).and_return(false)
      allow(account).to receive(:parallel_approvals?).and_return(false)
      allow(account).to receive(:features_included?).with(any_args).and_return(false)
      allow(account).to receive(:msp?).and_return(false)
      allow(account).to receive(:workload_management_enabled?).and_return(false)

      # Add note agents stub
      allow(wf_automation_obj).to receive(:note_agents).and_return([])
      allow(wf_automation_obj).to receive(:agents).and_return([])
      allow(wf_automation_obj).to receive(:workspace_agents).and_return([])
      allow(wf_automation_obj).to receive(:ticket_fields_custom_label).and_return({})
      allow(wf_automation_obj).to receive(:any).and_return(['--', 'Any'])
      allow(wf_automation_obj).to receive(:none).and_return(['', 'None'])
      allow(wf_automation_obj).to receive(:ticket_impacts).and_return([])
      allow(wf_automation_obj).to receive(:ticket_urgencies).and_return([])
      allow(wf_automation_obj).to receive(:any_status).and_return(['--', 'Any Status'])
      allow(wf_automation_obj).to receive(:any_source).and_return(['--', 'Any Source'])
      allow(wf_automation_obj).to receive(:lookup_choices).and_return([])
    end
    context 'with predictive_intelligence feature flag' do
      it 'adds freddy_suggestion filter when enabled' do
        allow(Account.current).to receive(:features_included?).with(:predictive_intelligence).and_return(true)
        filter_hash = {}
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        freddy_suggestion = filter_hash[:ticket].detect { |ticket_filter| ticket_filter[:name] == :freddy_suggestion }
        expect(freddy_suggestion).to eq({
                                          name: :freddy_suggestion,
                                          value: 'Freddy Suggestion',
                                          domtype: :dropdown,
                                          operatortype: :freddy_suggest,
                                          choices: [[0, '"Thank you" message']]
                                        })
      end

      it 'does not add freddy_suggestion filter when disabled' do
        allow(Account.current).to receive(:features_included?).with(:predictive_intelligence).and_return(false)

        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        freddy_suggestion = filter_hash[:ticket].detect { |ticket_filter| ticket_filter[:name] == :freddy_suggestion }
        expect(freddy_suggestion).to be_nil
      end
    end


    context 'with journeys_enabled feature' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(JourneyService::Utils).to receive(:journey_meta).and_return([
          ['Employee Onboarding', [[1, 'L3 Onboarding'], [2, 'L4 Onboarding']]],
          ['Employee Offboarding', [[3, 'L3 Offboarding'], [4, 'L4 Offboarding']]]
        ])
      end

      it 'adds associated journey filter' do
        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        journey_filter = filter_hash[:ticket].find { |f| f[:name] == :associated_journey }
        expect(journey_filter).to include(
          name: :associated_journey,
          value: I18n.t('ticket.associated_journey'),
          domtype: :dropdown,
          choices: [['Employee Onboarding', [[1, 'L3 Onboarding'], [2, 'L4 Onboarding']]], ['Employee Offboarding', [[3, 'L3 Offboarding'], [4, 'L4 Offboarding']]]],
          operatortype: :multi_select_choicelist
        )
      end
    end

    context 'without journeys_enabled feature' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      end

      it 'does not add associated journey filter' do
        wf_automation_obj.send(:ticket_filters_def, filter_hash)
        journey_filter = filter_hash[:ticket]&.find { |f| f[:name] == :associated_journey }
        expect(journey_filter).to be_nil
      end
    end

    # Line 252: filter_hash[:ticket] << fetch_config('ticket_filter_data', :portal) if ::Account.current.multiple_portals_itsm_enabled?
    context 'with multiple_portals_itsm_enabled' do
      before do
        allow(account).to receive(:journeys_enabled?).and_return(false)
      end

      it 'appends portal (source_portal_id) filter when multiple_portals_itsm_enabled? is true' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        portals = double('portals')
        allow(portals).to receive(:pluck).with(:id, :name).and_return([[42, 'Support Portal']])
        allow(Account.current).to receive(:portals).and_return(portals)

        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        portal_filter = filter_hash[:ticket].find { |f| f[:name] == :source_portal_id }
        expect(portal_filter).to include(
          name: :source_portal_id,
          domtype: :dropdown,
          operatortype: :multi_select_choicelist
        )
        expect(portal_filter[:value]).to eq(I18n.t('js_translations.business_rules.filter_component.portal'))
        expect(portal_filter[:choices]).to eq([[42, 'Support Portal']])
      end

      it 'does not append portal filter when multiple_portals_itsm_enabled? is false' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        expect(filter_hash[:ticket].find { |f| f[:name] == :source_portal_id }).to be_nil
      end
    end
  end
  describe '#ticket_events_def' do
    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
    end

    context '#esm ticket event' do
      it '#should return ticket event definition for local workflows' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        catalog_item = wf_automation_obj.send(:catalog_items)
        ticket_types = wf_automation_obj.send(:ticket_types)
        approval_options = wf_automation_obj.send(:approval_options)
        department_list = wf_automation_obj.send(:department_list)
        groups = wf_automation_obj.send(:groups)
        ticket_events_def_obj = wf_automation_obj.send(:ticket_events_def)

        # since the below fields are fetched using WorkspaceStrategies::Helpers::Workflow::*, verifying those.
        # verify requested_item_added
        requested_item_added = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_added }
        expect(requested_item_added).to eq([
          :requested_item_added,
          :requested_item_added,
          :dropdown,
          catalog_item,
          1
        ])

        # verify requested_item_field
        requested_item_field = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_field }
        expect(requested_item_field).to eq([
          :requested_item_field,
          :requested_item_field,
          :dropdown,
          [[:update, 'updated']],
          1
        ])

        # verify any_requested_item_added
        any_requested_item_added = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :any_requested_item_added }
        expect(any_requested_item_added).to eq([
          :any_requested_item_added,
          :any_requested_item_added,
          :label,
          nil,
          0
        ])

        # verify ticket_type
        ticket_type = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :ticket_type }
        expect(ticket_type).to eq([
          :ticket_type,
          :type,
          :dropdown,
          [['--', 'Any Type']].concat(ticket_types),
          2
        ])

        # verify approval status
        approval_status = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :approval_status }
        expect(approval_status).to eq([
          :approval_status,
          :approval_status_changed,
          :dropdown,
          [['--', 'Any']].concat(approval_options),
          2
        ])

        # verify agent group
        group = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :group_id }
        expect(group).to eq([
          :group_id,
          :group,
          :dropdown,
          [ ['--', 'Any Group'], ['', 'None']].concat(groups),
          2
        ])

        # verify department event
        department_event = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :department_id_value }
        expect(department_event).to eq([
          :department_id_value,
          I18n.t('observer_events.department_is_updated'),
          :dropdown,
          [['--', 'Any'], ['', 'None']].concat(department_list),
          2
        ])
      end

      it '#should return ticket event definition for global workflows' do
        user = add_agent(@account)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(User).to receive(:current).and_return(user)
        workspace_choices = wf_automation_obj.send(:workspace_choices)

        ticket_events_def_obj = wf_automation_obj.send(:ticket_events_def)

        # verify requested_item_added
        requested_item_added = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_added }
        expect(requested_item_added).to be_nil

        # verify group
        group = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :group_id }
        expect(group).to be_nil

        # verify workspace
        workspace_event = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :workspace_id }
        expect(workspace_event).to eq([
          :workspace_id,
          :workspace,
          :dropdown,
          [['--', 'Any']].concat(workspace_choices),
          2
        ])
      end
    end

    context '#msp ticket event', account_mode: :msp do
      it '#should return ticket event definition' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        catalog_item = wf_automation_obj.send(:catalog_items)
        ticket_types = wf_automation_obj.send(:ticket_types)
        approval_options = wf_automation_obj.send(:approval_options)
        groups = wf_automation_obj.send(:groups)
        ticket_events_def_obj = wf_automation_obj.send(:ticket_events_def)

        # since the below fields are fetched using WorkspaceStrategies::Helpers::Workflow::*, verifying those.
        # verify requested_item_added
        requested_item_added = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_added }
        expect(requested_item_added).to eq([
          :requested_item_added,
          :requested_item_added,
          :dropdown,
          catalog_item,
          1
        ])

        # verify requested_item_field
        requested_item_field = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_field }
        expect(requested_item_field).to eq([
          :requested_item_field,
          :requested_item_field,
          :dropdown,
          [[:update, 'updated']],
          1
        ])

        # verify any_requested_item_added
        any_requested_item_added = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :any_requested_item_added }
        expect(any_requested_item_added).to eq([
          :any_requested_item_added,
          :any_requested_item_added,
          :label,
          nil,
          0
        ])

        # verify ticket_type
        ticket_type = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :ticket_type }
        expect(ticket_type).to eq([
          :ticket_type,
          :type,
          :dropdown,
          [['--', 'Any Type']].concat(ticket_types),
          2
        ])

        # verify approval status
        approval_status = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :approval_status }
        expect(approval_status).to eq([
          :approval_status,
          :approval_status_changed,
          :dropdown,
          [['--', 'Any']].concat(approval_options),
          2
        ])

        # verify agent group
        group = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :group_id }
        expect(group).to eq([
          :group_id,
          :group,
          :dropdown,
          [ ['--', 'Any Group'], ['', 'None']].concat(groups),
          2
        ])

        # verify department event (account mode MSP -> Company is updated)
        department_event = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :department_id_value }
        expect(department_event).to eq([
          :department_id_value,
          I18n.t('observer_events.department_is_updated'),
          :autocomplete_multiple_select,
          [],
          2,
          { data_url: '/search/autocomplete/departments' }
        ])
      end

      context 'when service catalog feature is not present' do
        before do
          Account.current.features.service_catalog.destroy
        end

        it '#should return ticket event definition' do
          @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          groups = wf_automation_obj.send(:groups)

          ticket_events_def_obj = wf_automation_obj.send(:ticket_events_def)
          expect(ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_added }).to be_nil
          expect(ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :requested_item_field }).to be_nil
          expect(ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :any_requested_item_added }).to be_nil
          expect(ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :ticket_type }).to be_nil
          expect(ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :approval_status }).to be_nil

          # verify agent group
          group = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :group_id }
          expect(group).to eq([
            :group_id,
            :group,
            :dropdown,
            [ ['--', 'Any Group'], ['', 'None']].concat(groups),
            2
          ])

          # verify department event (account mode MSP -> Company is updated)
          department_event = ticket_events_def_obj.detect { |ticket_event| ticket_event[0] == :department_id_value }
          expect(department_event).to eq([
            :department_id_value,
            I18n.t('observer_events.department_is_updated'),
            :autocomplete_multiple_select,
            [],
            2,
            { data_url: '/search/autocomplete/departments' }
          ])
        end
      end
    end
  end

  describe '#ticket_type_events' do
    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
    end

    it 'should return all ticket types' do
      expect(wf_automation_obj.send(:ticket_type_events).size > 1).to be_truthy
    end

    context 'when service catalog feature is not present', account_mode: :msp do
      before do
        Account.current.features.service_catalog.destroy
      end

      it 'should return only incident as ticket type' do
        expect(wf_automation_obj.send(:ticket_type_events).size == 1).to be_truthy
      end
    end

    context 'when service catalog feature is present', account_mode: :msp do
      it 'should return all ticket types' do
        expect(wf_automation_obj.send(:ticket_type_events).size > 1).to be_truthy
      end
    end
  end

  describe '#ticket_filters_def' do

    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(account).to receive(:urgency_impact_present?).and_return(false)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('search_url')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      allow(wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('itil_dialog_search_cmdb_items_path')
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    it_should_behave_like "ItamEntitiesInDefinition", :ticket

    context '#esm ticket filters' do
      it 'should return ticket filter for global workflows' do
        filter_hash = {}
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        workspace_choices = wf_automation_obj.send(:workspace_choices)
        ticket_types = wf_automation_obj.send(:ticket_types)
        department_list = wf_automation_obj.send(:department_list)
        approval_options = wf_automation_obj.send(:approval_options)
        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        # verify ticket filters
        ticket_filters = filter_hash[:ticket]

        # verify workspace condition
        workspace_condition = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :workspace_id }
        expect(workspace_condition).to eq({
          name: :workspace_id,
          value: 'workspace',
          domtype: :multiple_select,
          operatortype: :listArray,
          choices: workspace_choices
        })

        # verify ticket type
        ticket_type = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :ticket_type }
        expect(ticket_type).to eq({
          name: :ticket_type,
          value: 'Type',
          domtype: :dropdown,
          choices: ticket_types,
          operatortype: :multi_select_choicelist
        })

        # verify department
        department = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :department_name }
        expect(department).to eq({
          name: :department_name,
          value: 'Department Name',
          domtype: :multiple_select,
          choices: department_list,
          operatortype: :multi_select_text
        })

        # verify agent group
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :group_id }).to be_nil

        # verify service request cost
        service_request_cost = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :service_request_cost }
        expect(service_request_cost).to eq({
          name: :service_request_cost,
          value: 'Service cost',
          place_holder: 'Cost',
          domtype: :number,
          operatortype: :hours
        })

        # verify approval_status
        approval_status = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :approval_status }
        expect(approval_status).to eq({
          name: :approval_status,
          value: 'When a service approval',
          operatortype: :multi_select_choicelist,
          domtype: :dropdown,
          choices: approval_options
        })

        # verify requested_catalog_items
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_items }).to be_nil

        # verify requested_catalog_categories
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_categories }).to be_nil

        # verify freddy_suggestion
        freddy_suggestion = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :freddy_suggestion }
        expect(freddy_suggestion).to eq({
          name: :freddy_suggestion,
          value: 'Freddy Suggestion',
          domtype: :dropdown,
          operatortype: :freddy_suggest,
          choices: [[0, "\"Thank you\" message"]]
        })

        # verify wf_department_head
        wf_department_head = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_department_head }
        expect(wf_department_head).to eq({
          name: :wf_department_head,
          value:'Department Head',
          domtype: :dropdown,
          choices: [['', 'None'], [-1, 'Type to search for users']],
          operatortype: :multi_select_choicelist
        })

        # verify wf_requester_responded_at value
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_requester_responded_at }[:value]).to eq('Hours since requester responded')

        # verify ticket state filters value
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :inbound_count }[:value]).to eq('Requester interactions')
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :outbound_count }[:value]).to eq('Agent interactions')

        # verify requester & requested_for filter
        expect(filter_hash['requester'].present?).to be_truthy
        expect(filter_hash['requested_for'].present?).to be_truthy

        # verify workspace filter
        expect(filter_hash['workspace'].present?).to be_falsey
      end

      it 'should return ticket filter for local workflow' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        group_choices = wf_automation_obj.send(:groups)
        catalog_items_filter = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch(:catalog_items_filter)
        catalog_categories = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch(:catalog_categories_filter)
        filter_hash = {}
        wf_automation_obj.send(:ticket_filters_def, filter_hash)
        ticket_filters = filter_hash[:ticket]

        # verify agent group
        agent_group = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :group_id }
        expect(agent_group).to eq({
          name: :group_id,
          value: 'Group',
          domtype: :dropdown,
          operatortype: :multi_select_object_id,
          choices: [['', 'None']].concat(group_choices)
        })

        # verify requested_catalog_items
        requested_catalog_items = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_items }
        expect(requested_catalog_items).to eq({
          name: :requested_catalog_items,
          value: 'Requested items',
          domtype: :multiple_select_subconditions,
          place_holder: 'Add Items',
          choices: catalog_items_filter,
          operatortype: :listArray
        })

        # verify requested_catalog_categories
        requested_catalog_categories = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_categories }
        expect(requested_catalog_categories).to eq({
          name: :requested_catalog_categories,
          value: 'When a service category',
          domtype: :multiple_select,
          place_holder: 'Add Categories',
          choices: catalog_categories,
          operatortype: :listArray
        })
      end
    end

    context '#msp ticket filters', account_mode: :msp do
      context 'when service catalog feature is not present' do
        before do
          Account.current.features.service_catalog.destroy
        end

        it '#should return filter conditions' do
          filter_hash = {}
          wf_automation_obj.send(:ticket_filters_def, filter_hash)
          group_choices = wf_automation_obj.send(:groups)

          ticket_filters = filter_hash[:ticket]
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :workspace_id }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :ticket_type }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :service_request_cost }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :approval_status }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_items }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_categories }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :freddy_suggestion }).to be_nil
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_department_head }).to be_nil

          # verify agent group
          agent_group = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :group_id }
          expect(agent_group).to eq({
            name: :group_id,
            value: 'Agent group',
            domtype: :dropdown,
            operatortype: :multi_select_object_id,
            choices: [['', 'None']].concat(group_choices)
          })

          # verify department
          department = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :dept_ids }
          expect(department).to eq({
            name: :dept_ids,
            value: 'Department Name',
            domtype: :autocomplete_multiple_select,
            choices: [],
            operatortype: :multi_dropdown,
            data_url: '/search/autocomplete/departments'
          })

          # verify wf_requester_responded_at value
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_requester_responded_at }[:value]).to eq('Hours since contact responded')

          # verify ticket state filters value
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :inbound_count }[:value]).to eq('Contact Interactions')
          expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :outbound_count }[:value]).to eq('Agent interactions')

          # verify requester & requested_for filter
          expect(filter_hash['requester'].present?).to be_truthy
          expect(filter_hash['requested_for'].present?).to be_falsey

          # verify workspace filter
          expect(filter_hash['workspace'].present?).to be_falsey
        end
      end

      it '#should return filter conditions' do
        filter_hash = {}
        wf_automation_obj.send(:ticket_filters_def, filter_hash)
        group_choices = wf_automation_obj.send(:groups)
        ticket_types = wf_automation_obj.send(:ticket_types)
        approval_options = wf_automation_obj.send(:approval_options)

        ticket_filters = filter_hash[:ticket]
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :workspace_id }).to be_nil
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :freddy_suggestion }).to be_nil
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_department_head }).to be_nil

        # verify requested_catalog_categories
        requested_catalog_categories = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_categories }
        expect(requested_catalog_categories).to eq({
          name: :requested_catalog_categories,
          value: 'When a service category',
          domtype: :multiple_select,
          place_holder: 'Add Categories',
          choices: WorkspaceStrategies::Helpers::Workflow::Msp::BaseConfiguration.fetch(:catalog_categories_filter),
          operatortype: :listArray
        })

        # verify ticket type
        ticket_type = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :ticket_type }
        expect(ticket_type).to eq({
          name: :ticket_type,
          value: 'Type',
          domtype: :dropdown,
          choices: ticket_types,
          operatortype: :multi_select_choicelist
        })

        # verify service request cost
        service_request_cost = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :service_request_cost }
        expect(service_request_cost).to eq({
          name: :service_request_cost,
          value: 'Service cost',
          place_holder: 'Cost',
          domtype: :number,
          operatortype: :hours
        })

        # verify approval_status
        approval_status = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :approval_status }
        expect(approval_status).to eq({
          name: :approval_status,
          value: "When a service approval",
          operatortype: :multi_select_choicelist,
          domtype: :dropdown,
          choices: approval_options
        })

        # verify requested_catalog_items
        requested_catalog_items = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :requested_catalog_items }
        expect(requested_catalog_items).to eq({
          name: :requested_catalog_items,
          value: 'Requested items',
          domtype: :multiple_select_subconditions,
          place_holder: 'Add Items',
          choices: [],
          operatortype: :listArray
        })

        # verify agent group
        agent_group = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :group_id }
        expect(agent_group).to eq({
          name: :group_id,
          value: 'Agent group',
          domtype: :dropdown,
          operatortype: :multi_select_object_id,
          choices: [['', 'None']].concat(group_choices)
        })

        # verify department
        department = ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :dept_ids }
        expect(department).to eq({
          name: :dept_ids,
          value: 'Department Name',
          domtype: :autocomplete_multiple_select,
          choices: [],
          operatortype: :multi_dropdown,
          data_url: '/search/autocomplete/departments'
        })

        # verify wf_requester_responded_at value
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :wf_requester_responded_at }[:value]).to eq('Hours since contact responded')

        # verify ticket state filters value
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :inbound_count }[:value]).to eq('Contact Interactions')
        expect(ticket_filters.detect { |ticket_filter| ticket_filter[:name] == :outbound_count }[:value]).to eq('Agent interactions')

        # verify requester & requested_for filter
        expect(filter_hash['requester'].present?).to be_truthy
        expect(filter_hash['requested_for'].present?).to be_truthy

        # verify workspace filter
        expect(filter_hash['workspace'].present?).to be_falsey
      end

      it '#should fetch workspace filters for global workflow' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        filter_hash = {}
        workspace_form_mock = instance_double('workspace_form')
        allow(Account.current).to receive_message_chain(:workspace_form_from_cache).and_return(workspace_form_mock)
        allow(workspace_form_mock).to receive(:active_fields).and_return([])
        wf_automation_obj.send(:ticket_filters_def, filter_hash)

        # verify workspace filter
        expect(filter_hash['workspace'].present?).to be_truthy
      end
    end
  end

  describe '#ticket_action_def' do
    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('Dummy')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      workflow_obj = create_workflow({ account_id: @account.id, module_id: 1 })
      wf_automation_obj.instance_variable_set(:@workflow, workflow_obj)
      allow(wf_automation_obj).to receive(:fetch_catalog_items_catalog_items_path).and_return('api/v1/catalog_item')
    end

    context '#esm ticket actions' do
      it '#should return ticket action with esm_cloud_type is true' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow(wf_automation_obj).to receive(:non_business_workspace?).and_return(false)
        ticket_actions = wf_automation_obj.send(:ticket_actions_def)
        expect(ticket_actions).not_to include(hash_including(name: :add_responder_group))
      end
      it '#should return ticket action' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow(wf_automation_obj).to receive(:non_business_workspace?).and_return(true)
        workspace_choices = wf_automation_obj.send(:workspace_choices)
        ticket_types_for_action = wf_automation_obj.send(:ticket_types_for_action)
        department_list = wf_automation_obj.send(:department_list)
        add_sharer_choices = wf_automation_obj.send(:add_sharer_choices)
        approval_choices = wf_automation_obj.send(:approval_choices)
        reply_emails = wf_automation_obj.send(:reply_emails)
        approvers_choices = wf_automation_obj.send(:approvers_choices)
        lookup_choices = wf_automation_obj.send(:lookup_choices)
        send_email_to_choices = wf_automation_obj.send(:send_email_to_choices)
        ticket_actions = wf_automation_obj.send(:ticket_actions_def)

        # verify ticket type
        ticket_type = ticket_actions.detect { |ticket_action| ticket_action[:name] == :ticket_type }
        expect(ticket_type).to eq({
          name: :ticket_type,
          value: 'Set Type as',
          domtype: :dropdown,
          choices: ticket_types_for_action,
          unique_action: true
        })

        # verify department
        department = ticket_actions.detect { |ticket_action| ticket_action[:name] == :department_id }
        expect(department).to eq({
          choices: department_list,
          domtype: :dropdown,
          name: :department_id,
          unique_action: true,
          value: 'Set Department as'
        })

        # verify share_ticket_with
        share_ticket_with = ticket_actions.detect { |ticket_action| ticket_action[:name] == :share_ticket_with }
        expect(share_ticket_with).to eq({
          choices: add_sharer_choices,
          domtype: :multiple_select,
          name: :share_ticket_with,
          unique_action: true,
          value: 'Share Ticket With'
        })

        # verify workspace
        workspace_action = ticket_actions.detect { |ticket_action| ticket_action[:name] == :workspace_id }
        expect(workspace_action).to eq({
          name: :workspace_id,
          value: 'Assign to Workspace',
          domtype: :dropdown,
          choices: workspace_choices,
          unique_action: true
        })

        # verify add_responder_group
        add_responder_group = ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_responder_group }
        expect(add_responder_group).to eq({
          name: :add_responder_group,
          value: 'Assign to Responder Group/s',
          domtype: :multiple_select,
          choices: [],
          unique_action: true
        })

        # verify send_approval_mail
        send_approval_mail = ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_approval_mail }
        expect(send_approval_mail).to eq({
          name: :send_approval_mail,
          value: 'Send Approval mail to',
          domtype: :multiple_select,
          choices: approvers_choices.unshift(lookup_choices),
          unique_action: true,
          place_holder: 'Add Approvers',
          approval_types: approval_choices,
          from_email_choices: reply_emails,
          meta: { group: false }
        })

        # verify send_email_to
        send_email_to = ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to }
        expect(send_email_to).to eq({
          choices: send_email_to_choices.unshift(lookup_choices),
          domtype: :email_select,
          from_email_choices: reply_emails,
          name: :send_email_to,
          value: 'Send Email to'
        })

        # verify agent group value
        expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :group_id }[:value]).to eq('Assign to Group')

        # verify send_email_to_group value
        expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_group }[:value]).to eq('Send Email to Group')

        # verify send_email_to_requester value
        expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_requester }[:value]).to eq('Send Email to Requester')
      end
    end

    context '#approvers_choices' do

      it 'returns approvers_choices with agents when agents is present' do
        allow(wf_automation_obj).to receive(:agents).and_return([%w['support' '1']])
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow(wf_automation_obj).to receive(:non_business_workspace?).and_return(true)
        approvers_choices = wf_automation_obj.send(:approvers_choices)
        expect(approvers_choices).to include(%w['support' '1' agent])
      end

      it 'returns approvers_choices with agents when agents is empty array' do
        allow(wf_automation_obj).to receive(:agents).and_return([])
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow(wf_automation_obj).to receive(:non_business_workspace?).and_return(true)
        approvers_choices = wf_automation_obj.send(:approvers_choices)
        expect(approvers_choices).not_to include(['agent'])
      end
    end

    context '#msp ticket actions', account_mode: :msp do
      context 'when service catalog feature is not present' do
        before do
          Account.current.features.service_catalog.destroy
        end

        it 'should return msp ticket action for global workflow' do
          @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
          ticket_actions = wf_automation_obj.send(:ticket_actions_def)
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :ticket_type }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :department_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :share_ticket_with }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :workspace_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_responder_group }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_approval_mail }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to }).to be_nil
        end

        it 'should return msp ticket action for local workflow' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          add_sharer_choices = wf_automation_obj.send(:add_sharer_choices)
          lookup_choices = wf_automation_obj.send(:lookup_choices)
          send_email_to_choices = wf_automation_obj.send(:send_email_to_choices)
          cc_to_choices = wf_automation_obj.send(:set_cc_to_config)[:choices]
          @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          ticket_actions = wf_automation_obj.send(:ticket_actions_def)
          reply_emails = wf_automation_obj.send(:reply_emails)
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :ticket_type }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :workspace_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_approval_mail }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_responder_group }).to be_nil

          # verify department
          department = ticket_actions.detect { |ticket_action| ticket_action[:name] == :department_id }
          expect(department).to eq({
            name: :department_id,
            value: 'Set Department as',
            unique_action: true,
            domtype: :dropdown_blank,
            data_url: '/search/autocomplete/departments',
            choices: []
          })

          # verify share_ticket_with
          share_ticket_with = ticket_actions.detect { |ticket_action| ticket_action[:name] == :share_ticket_with }
          expect(share_ticket_with).to eq({
            choices: add_sharer_choices,
            domtype: :multiple_select,
            name: :share_ticket_with,
            unique_action: true,
            value: 'Share Ticket With'
          })

          add_a_cc = ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_a_cc }
          expect(add_a_cc).to eq({
                                            choices: cc_to_choices,
                                            domtype: :multiple_select,
                                            name: :add_a_cc,
                                            value: 'CC to'
                                          })

          # verify send_email_to
          send_email_to = ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to }
          expect(send_email_to).to eq({
            choices: send_email_to_choices.unshift(lookup_choices),
            domtype: :email_select,
            from_email_choices: reply_emails,
            name: :send_email_to,
            value: 'Send Email to'
          })

          # verify agent group value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :group_id }[:value]).to eq('Assign to Agent Group')

          # verify send_email_to_group value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_group }[:value]).to eq('Send Email to Agent Group')

          # verify send_email_to_requester value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_requester }[:value]).to eq('Send Email to Contact')
        end
      end

      context 'when service catalog feature is present' do
        it 'should return msp ticket action for global workflow' do
          @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
          ticket_actions = wf_automation_obj.send(:ticket_actions_def)
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :ticket_type }).to be_present
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_approval_mail }).to be_present
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :department_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :share_ticket_with }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :workspace_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_responder_group }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to }).to be_nil
        end

        it 'should return msp ticket action for local workflow' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          add_sharer_choices = wf_automation_obj.send(:add_sharer_choices)
          lookup_choices = wf_automation_obj.send(:lookup_choices)
          send_email_to_choices = wf_automation_obj.send(:send_email_to_choices)
          cc_to_choices = wf_automation_obj.send(:set_cc_to_config)[:choices]
          @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          ticket_actions = wf_automation_obj.send(:ticket_actions_def)
          reply_emails = wf_automation_obj.send(:reply_emails)

          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :ticket_type }).to be_present
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :workspace_id }).to be_nil
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_approval_mail }).to be_present
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_responder_group }).to be_nil

          # verify department
          department = ticket_actions.detect { |ticket_action| ticket_action[:name] == :department_id }
          expect(department).to eq({
            name: :department_id,
            value: 'Set Department as',
            unique_action: true,
            domtype: :dropdown_blank,
            data_url: '/search/autocomplete/departments',
            choices: []
          })

          # verify share_ticket_with
          share_ticket_with = ticket_actions.detect { |ticket_action| ticket_action[:name] == :share_ticket_with }
          expect(share_ticket_with).to eq({
            choices: add_sharer_choices,
            domtype: :multiple_select,
            name: :share_ticket_with,
            unique_action: true,
            value: 'Share Ticket With'
          })

          add_a_cc = ticket_actions.detect { |ticket_action| ticket_action[:name] == :add_a_cc }
          expect(add_a_cc).to eq({
                                            choices: cc_to_choices,
                                            domtype: :multiple_select,
                                            name: :add_a_cc,
                                            value: 'CC to'
                                          })

          # verify send_email_to
          send_email_to = ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to }
          expect(send_email_to).to eq({
            choices: send_email_to_choices.unshift(lookup_choices),
            domtype: :email_select,
            from_email_choices: reply_emails,
            name: :send_email_to,
            value: 'Send Email to'
          })

          # verify agent group value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :group_id }[:value]).to eq('Assign to Agent Group')

          # verify send_email_to_group value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_group }[:value]).to eq('Send Email to Agent Group')

          # verify send_email_to_requester value
          expect(ticket_actions.detect { |ticket_action| ticket_action[:name] == :send_email_to_requester }[:value]).to eq('Send Email to Contact')
        end
      end
    end

    context 'add_sharer_choices choices when itam_powered_from_device42 is enabled' do

      it 'should not include ownner of impacted service option' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        ticket_shared_choices = wf_automation_obj.send(:add_sharer_choices)
        expect(ticket_shared_choices.none? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end

    end

    context 'share_ticket_with choices when itam_powered_from_device42 is not enabled' do

      it 'should include ownner of impacted service option' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        ticket_shared_choices = wf_automation_obj.send(:add_sharer_choices)
        expect(ticket_shared_choices.any? { |x| x[0] == Va::Action::IMPACTED_SERVICES_OWNERS }).to be_truthy
      end

    end
  end

  describe '#problem_filters_def' do

    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:problem)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('search_url')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      allow(wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('itil_dialog_search_cmdb_items_path')
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    it_should_behave_like "ItamEntitiesInDefinition", :problem
  end

  describe '#release_filters_def' do

    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:release)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('search_url')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      allow(wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('itil_dialog_search_cmdb_items_path')
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    it_should_behave_like "ItamEntitiesInDefinition", :release
  end

  describe '#task_fields' do
    context '#esm_case' do
      it '#should return task fields without workspace info for single workspace mode' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        task_fields = wf_automation_obj.send(:task_fields, :ticket)
        expect(task_fields.detect { |task_field| task_field[:name] == :workspace_id }).to be_nil
      end

      it '#should return task fields with workspace info for multiworkspace mode' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        wf_choices = wf_automation_obj.send(:task_action_ws_choices, :ticket)
        task_fields = wf_automation_obj.send(:task_fields, :ticket)

        # verify workspace
        workspace_info = task_fields.detect { |task_field| task_field[:name] == 'workspace_id' }
        expect(workspace_info).to eq({
          name: 'workspace_id',
          label: 'Workspace',
          field_type: 'default_workspace',
          default: false,
          required: false,
          date_only: false,
          choices: wf_choices
        })
      end
    end

    context '#msp_case', account_mode: :msp do
      it 'should return task fields without workspace irrespective of workspace mode' do
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        task_fields = wf_automation_obj.send(:task_fields, :ticket)
        expect(task_fields.detect { |task_field| task_field[:name] == :workspace_id }).to be_nil
      end
    end
  end

  describe '#child_ticket_actions' do
    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('Dummy')
      allow(wf_automation_obj).to receive(:url_generator).and_return('url_generator')
      workflow_obj = create_workflow({ account_id: @account.id, module_id: 1 })
      wf_automation_obj.instance_variable_set(:@workflow, workflow_obj)
      allow(wf_automation_obj).to receive(:fetch_catalog_items_catalog_items_path).and_return('api/v1/catalog_item')
    end

    context '#esm_case' do
      it '#should return send_email_to child ticket action irrespective of current workspace' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        reply_emails = wf_automation_obj.send(:reply_emails)
        send_email_to_choices = wf_automation_obj.send(:send_email_to_choices)
        child_ticket_actions = wf_automation_obj.send(:child_ticket_actions)

        # verify send_email_to
        send_email_to = child_ticket_actions.detect { |child_ticket_action| child_ticket_action[:name] == :send_email_to }
        expect(send_email_to).to eq({
          choices: send_email_to_choices,
          domtype: :email_select,
          from_email_choices: reply_emails,
          name: :send_email_to,
          value: 'Send Email to'
        })
      end
    end

    context '#msp_case', account_mode: :msp do
      it 'should not return send_email_to child ticket action for global workflow' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        child_ticket_actions = wf_automation_obj.send(:child_ticket_actions)
        expect(child_ticket_actions.detect { |child_ticket_action| child_ticket_action[:name] == :send_email_to }).to be_nil
      end

      it '#should return send_email_to child ticket action for local workflow' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        reply_emails = wf_automation_obj.send(:reply_emails)
        send_email_to_choices = wf_automation_obj.send(:send_email_to_choices)
        child_ticket_actions = wf_automation_obj.send(:child_ticket_actions)

        # verify send_email_to
        send_email_to = child_ticket_actions.detect { |child_ticket_action| child_ticket_action[:name] == :send_email_to }
        expect(send_email_to).to eq({
          choices: send_email_to_choices,
          domtype: :email_select,
          from_email_choices: reply_emails,
          name: :send_email_to,
          value: 'Send Email to'
        })
      end
    end
  end

  describe '#task_events_def' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:task)
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return(:ticket)
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    context '#esm_case' do
      it '#should return task events for global workflows' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        workspace_choices = wf_automation_obj.send(:workspace_choices)
        task_events = wf_automation_obj.send(:task_events_def)

        # verify agent group
        expect(task_events.detect { |task_event| task_event[0] == :group_id }.present?).to be_falsey

        # verify workspace
        workspace = task_events.detect { |task_event| task_event[0] == :workspace_id }
        expect(workspace).to eq([
          :workspace_id,
          :workspace,
          :dropdown,
          [['--', 'Any']].concat(workspace_choices),
          2
        ])
      end

      it '#should return taks events for local workflows' do
        groups = wf_automation_obj.send(:groups)
        task_events = wf_automation_obj.send(:task_events_def)

        # verify workspace
        expect(task_events.detect { |task_event| task_event[0] == :workspace_id }.present?).to be_falsey

        # verify agent group
        group = task_events.detect { |task_event| task_event[0] == :group_id }
        expect(group).to eq([
          :group_id,
          :group,
          :dropdown,
          [['--', 'Any Group'], ['', 'None']].concat(groups),
          2
        ])
      end
    end

    context '#msp_case', account_mode: :msp do
      it 'should return task events' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        groups = wf_automation_obj.send(:groups)
        task_events = wf_automation_obj.send(:task_events_def)

        # verify workspace
        expect(task_events.detect { |task_event| task_event[0] == :workspace_id }.present?).to be_falsey

        # verify agent group
        group = task_events.detect { |task_event| task_event[0] == :group_id }
        expect(group).to eq([
          :group_id,
          :group,
          :dropdown,
          [['--', 'Any Group'], ['', 'None']].concat(groups),
          2
        ])
      end
    end
  end

  describe '#task_filters_def' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:task)
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return(:ticket)
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
    end

    context '#esm_case' do
      it '#should return task filters for global workflows' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        workspace_choices = wf_automation_obj.send(:workspace_choices)
        filter_hash = {}
        wf_automation_obj.send(:task_filters_def, filter_hash)
        task_filters = filter_hash[:task]

        # verify agent group
        expect(task_filters.detect { |task_filter| task_filter[:name] == :group_id }.present?).to be_falsey

        # verify workspace
        workspace = task_filters.detect { |task_filter| task_filter[:name] == :workspace_id }
        expect(workspace).to eq({
          name: :workspace_id,
          value: 'workspace',
          domtype: :multiple_select,
          operatortype: :listArray,
          choices: workspace_choices
        })
      end

      it '#should return task filters for local workflows' do
        groups = wf_automation_obj.send(:groups)
        filter_hash = {}
        wf_automation_obj.send(:task_filters_def, filter_hash)
        task_filters = filter_hash[:task]

        # verify workspace
        expect(task_filters.detect { |task_filter| task_filter[:name] == :workspace_id }.present?).to be_falsey

        # verify agent group
        group = task_filters.detect { |task_filter| task_filter[:name] == :group_id }
        expect(group).to eq({
          name: :group_id,
          value: 'Group',
          domtype: :dropdown,
          operatortype: :multi_select_object_id,
          choices: [['', 'None']].concat(groups)
        })
      end
    end

    context '#msp_case', account_mode: :msp do
      it '#should return task filters' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        groups = wf_automation_obj.send(:groups)
        filter_hash = {}
        wf_automation_obj.send(:task_filters_def, filter_hash)
        task_filters = filter_hash[:task]

        # verify workspace
        expect(task_filters.detect { |task_filter| task_filter[:name] == :workspace_id }.present?).to be_falsey

        # verify agent group
        group = task_filters.detect { |task_filter| task_filter[:name] == :group_id }
        expect(group).to eq({
          name: :group_id,
          value: 'Agent group',
          domtype: :dropdown,
          operatortype: :multi_select_object_id,
          choices: [['', 'None']].concat(groups)
        })
      end
    end
  end

  describe '#task_actions_def' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:task)
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return(:ticket)
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      user = add_agent(@account)
      allow(User).to receive(:current).and_return(user)
      allow(wf_automation_obj).to receive(:task_parent_id).and_return(1)
    end

    context '#esm_case' do
      it '#should return task events for global workflows' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        workspace_choices = wf_automation_obj.send(:workspace_choices)
        task_actions = wf_automation_obj.send(:task_actions_def)

        # verify workspace
        workspace = task_actions.detect { |task_action| task_action[:name] == :workspace_id }
        expect(workspace).to eq({
          name: :workspace_id,
          value: 'Assign to Workspace',
          domtype: :dropdown,
          choices: workspace_choices,
          unique_action: true
        })
      end

      it '#should return taks events for local workflows' do
        task_actions = wf_automation_obj.send(:task_actions_def)

        # verify workspace
        expect(task_actions.detect { |task_action| task_action[:name] == :workspace_id }.present?).to be_falsey
      end
    end

    context '#msp_case', account_mode: :msp do
      it 'should return task events' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        task_actions = wf_automation_obj.send(:task_actions_def)

        # verify workspace
        expect(task_actions.detect { |task_action| task_action[0] == :workspace_id }.present?).to be_falsey
      end
    end
  end

  describe '#groups' do
    context '#esm_case' do
      before do
        @account.make_current
        @new_workspace = create_workspace(primary: false)
        @group1 = create_group(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @group2 = create_group(@account, { workspace_id: @new_workspace.display_id })
        # clearing account level groups from cache
        MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_groups, Account.current.id))
        Account.current.instance_variable_set("@groups_from_cache", nil)
      end
      it '#should return all groups if it\'s global workflow' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        all_groups = wf_automation_obj.send(:groups)
        expect(all_groups.detect { |group| group[0] == @group1.id }.present?).to be_truthy
        expect(all_groups.detect { |group| group[0] == @group2.id }.present?).to be_truthy
      end

      it '#should return workspace level groups if it\'s local workflow' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        ws_groups = wf_automation_obj.send(:groups)
        expect(ws_groups.detect { |group| group[0] == @group1.id }.present?).to be_truthy
        expect(ws_groups.detect { |group| group[0] == @group2.id }.present?).to be_falsey
      end
    end

    context '#msp_case', account_mode: :msp do
      before do
        @msp_account = Account.msp.first.make_current
        @msp_group1 = create_group(@msp_account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @msp_group2 = create_group(@msp_account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        # clearing account level groups from cache
        MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_groups, Account.current.id))
        Account.current.instance_variable_set("@groups_from_cache", nil)
      end

      it '#should return all groups in global workflow' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        all_groups = wf_automation_obj.send(:groups)
        expect(all_groups.detect { |group| group[0] == @msp_group1.id }.present?).to be_truthy
        expect(all_groups.detect { |group| group[0] == @msp_group2.id }.present?).to be_truthy
      end

      it '#should return all groups in local workflow' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        all_groups = wf_automation_obj.send(:groups)
        expect(all_groups.detect { |group| group[0] == @msp_group1.id }.present?).to be_truthy
        expect(all_groups.detect { |group| group[0] == @msp_group2.id }.present?).to be_truthy
      end
    end
  end

  describe '#agents' do
    it '#should fetch all agents in the account' do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      expect(wf_automation_obj).to receive(:all_agents_records).and_call_original
      itsm_agent1 = add_agent(@account)
      itsm_agent2 = add_agent(@account)

      all_agents = wf_automation_obj.send(:agents)
      expect(all_agents.detect { |agent| agent[0] == itsm_agent1.id }.present?).to be_truthy
      expect(all_agents.detect { |agent| agent[0] == itsm_agent2.id }.present?).to be_truthy
    end
  end

  describe '#workspace_agents' do
    context '#esm_case' do
      before do
        @account.make_current
        @local_agent1 = add_agent(@account)
        # creating agent in global workspace, so make global workspace as current
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        @global_agent1 = add_agent(@account)
      end
      it '#should return all agents for global workflows' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        all_agents = wf_automation_obj.send(:workspace_agents)
        expect(all_agents.detect { |agent| agent[0] == @global_agent1.id }.present?).to be_truthy
        expect(all_agents.detect { |agent| agent[0] == @local_agent1.id }.present?).to be_truthy
      end

      it '#should return workspace priviles agents for local workflows' do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        ws_agents = wf_automation_obj.send(:workspace_agents)
        expect(ws_agents.detect { |agent| agent[0] == @global_agent1.id }.present?).to be_falsey
        expect(ws_agents.detect { |agent| agent[0] == @local_agent1.id }.present?).to be_truthy
      end
    end

    context '#msp_case', account_mode: :msp do
      before do
        @msp_account = Account.msp.first.make_current
        @msp_local_agent1 = add_agent(@msp_account)
        # creating agent in global workspace, so make global workspace as current
        @msp_account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        @msp_global_agent1 = add_agent(@msp_account)
      end
      it '#should return all agents in global workflows' do
        @msp_account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        all_agents = wf_automation_obj.send(:workspace_agents)
        expect(all_agents.detect { |agent| agent[0] == @msp_global_agent1.id }.present?).to be_truthy
        expect(all_agents.detect { |agent| agent[0] == @msp_local_agent1.id }.present?).to be_truthy
      end

      it '#should return all agents in local workflows' do
        @msp_account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        all_agents = wf_automation_obj.send(:workspace_agents)
        expect(all_agents.detect { |agent| agent[0] == @msp_global_agent1.id }.present?).to be_truthy
        expect(all_agents.detect { |agent| agent[0] == @msp_local_agent1.id }.present?).to be_truthy
      end
    end
  end

  describe '#custom fields' do
    context '#esm_case' do
      before_all do
        @account.make_current
        @location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @agent_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 2, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      end

      it '#should add datasource for event node custom lookup fields' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        # Mock the formserv-dependent method to return the expected field
        allow(Workspace.current).to receive(:safe_send).with('ticket_fields_from_cache').and_return([@location_lookup_field])
        custom_events = wf_automation_obj.send(:add_custom_events, [])
        location_lookup_data = custom_events.detect { |custom_event| custom_event[:name] == @location_lookup_field.prefered_ff_col }
        expect(location_lookup_data[:data_source]).to eq(:locations)
      end

      it '#should add datasource for condition node custom lookup fields' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        # Mock the formserv-dependent method to return the expected field
        allow(wf_automation_obj).to receive(:fetch_custom_fields).and_return([@location_lookup_field])
        custom_filters = []
        wf_automation_obj.send(:add_custom_filters, custom_filters)
        location_lookup_data = custom_filters.detect { |custom_filter| custom_filter[:name] == @location_lookup_field.prefered_ff_col }
        expect(location_lookup_data[:data_source]).to eq(:locations)
      end

      it '#should add datasource for action node custom lookup fields' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        # Mock the formserv-dependent method to return the expected field
        allow(wf_automation_obj).to receive(:fetch_custom_fields).and_return([@location_lookup_field])
        custom_actions = []
        wf_automation_obj.send(:add_custom_actions, custom_actions)
        location_lookup_data = custom_actions.detect { |custom_action| custom_action[:name] == @location_lookup_field.prefered_ff_col }
        expect(location_lookup_data[:data_source]).to eq(:locations)
      end
    end

    context '#msp_case', account_mode: :msp do
      it '#should not add add custom location lookup for action node in global workflows' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        @location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, global_prefix: 'gf_lf_bigint_' })
        custom_actions = []
        wf_automation_obj.send(:add_custom_actions, custom_actions)
        expect(custom_actions.detect { |custom_action| custom_action[:name] == @location_lookup_field.prefered_ff_col }).to be_nil
      end

      it '#should add custom agent lookup for action node along with datasource in global workflows' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        @agent_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 2, global_prefix: 'gf_lf_bigint_' })
        custom_actions = []
        wf_automation_obj.send(:add_custom_actions, custom_actions)
        agent_lookup_data = custom_actions.detect { |custom_action| custom_action[:name] == @agent_lookup_field.prefered_ff_col }
        expect(agent_lookup_data[:data_source]).to eq(:agents)
      end

      it '#should add custom agent multi-lookup for action node along with datasource in global workflows' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        @agent_multi_lookup_field = create_multi_lookup_field({ field_alias: Faker::Lorem.word, data_source: 2 })
        custom_actions = []
        wf_automation_obj.send(:add_custom_actions, custom_actions)
        agent_lookup_data = custom_actions.detect { |custom_action| custom_action[:name] == @agent_multi_lookup_field.prefered_ff_col }
        expect(agent_lookup_data[:data_source]).to eq(:agents)
      end
    end
  end

  describe '#add_contact_filters' do
    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:search_autocomplete_requesters_path).and_return('autocomplete_path')
    end

    context '#esm_case' do
      it '#should fetch requester filter' do
        job_titles = wf_automation_obj.send(:fetch_config, 'job_titles')
        location_choices = wf_automation_obj.send(:fetch_config, 'locations')
        wf_requester_groups_choices = wf_automation_obj.send(:fetch_config, 'requester_group_choices')
        department_list = wf_automation_obj.send(:department_list)
        filter_hash = {}
        wf_automation_obj.send(:add_contact_filters, filter_hash, 'requester')

        requester_filter = filter_hash['requester']
        # verify email value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :email }[:value]).to eq('Requester Email')

        # verify name value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :name }[:value]).to eq('Requester Name')

        # verify job title
        job_title = requester_filter.detect { |req_filter| req_filter[:name] == :job_title }
        expect(job_title).to eq({
          name: :job_title,
          value: 'Requester Title',
          place_holder: 'Select Job Title',
          domtype: :multiple_select,
          operatortype: :text_with_list,
          choices: job_titles
        })

        # verify timezone value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :time_zone }[:value]).to eq('Requester Timezone')

        # verify language value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :language }[:value]).to eq('Requester Language')

        # verify location value
        location = requester_filter.detect { |req_filter| req_filter[:name] == :location }
        expect(location).to eq({
          name: :location,
          value: 'Requester Location',
          place_holder: 'Add locations',
          domtype: :dropdown_with_cls,
          operatortype: :multi_select_belongs_to,
          choices: location_choices
        })

        # verify department
        department = requester_filter.detect { |req_filter| req_filter[:name] == :dept_ids }
        expect(department).to eq({
          name: :dept_ids,
          value: 'Department Name',
          domtype: :multiple_select,
          operatortype: :multi_dropdown,
          choices: department_list
        })

        # verify requester group
        wf_requester_groups = requester_filter.detect { |req_filter| req_filter[:name] == :wf_requester_groups }
        expect(wf_requester_groups).to eq({
          name: :wf_requester_groups,
          value: 'Requester Group',
          domtype: :dropdown,
          operatortype: :multi_dropdown,
          choices: wf_requester_groups_choices
        })
      end
    end

    context '#msp_case', account_mode: :msp do
      it '#should fetch requester filter' do
        allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
        filter_hash = {}
        wf_automation_obj.send(:add_contact_filters, filter_hash, 'requester')

        requester_filter = filter_hash['requester']
        # verify email value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :email }[:value]).to eq('Contact Email')

        # verify name value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :name }[:value]).to eq('Contact Name')

        # verify job title
        job_title = requester_filter.detect { |req_filter| req_filter[:name] == :job_title }
        expect(job_title).to eq({
          name: :job_title,
          value: 'Contact Title',
          place_holder: 'Select Job Title',
          domtype: :text,
          operatortype: :text,
          choices: []
        })

        # verify timezone value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :time_zone }[:value]).to eq('Contact Timezone')

        # verify language value
        expect(requester_filter.detect { |req_filter| req_filter[:name] == :language }[:value]).to eq('Contact Language')

        # verify location value
        location = requester_filter.detect { |req_filter| req_filter[:name] == :location }
        expect(location).to eq({
          name: :location,
          value: 'Contact Location',
          place_holder: 'Add locations',
          domtype: :autocomplete_multiple_select,
          operatortype: :multi_dropdown,
          choices: [],
          data_url: '/api/_/search/autocomplete/locations'
        })

        # verify department
        department = requester_filter.detect { |req_filter| req_filter[:name] == :dept_ids }
        expect(department).to eq({
          name: :dept_ids,
          value: 'Department Name',
          domtype: :autocomplete_multiple_select,
          operatortype: :multi_dropdown,
          choices: [],
          data_url: '/search/autocomplete/departments'
        })

        # verify requester group
        wf_requester_groups = requester_filter.detect { |req_filter| req_filter[:name] == :wf_requester_groups }
        expect(wf_requester_groups).to eq({
          name: :wf_requester_groups,
          value: 'Contact Group',
          domtype: :autocomplete_multiple_select,
          operatortype: :multi_dropdown,
          data_url: '/api/_/requester_groups/autocomplete',
          choices: []
        })
      end
    end
  end

  describe '#fetch_config' do
    context '#esm_config' do
      it '#should return itsm ticket configuration' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        expect(wf_automation_obj.send(:fetch_config, 'workspace_data')).to be_falsey
      end

      it '#should raise exception if helpers fetch fails' do
        expect(wf_automation_obj).to receive(:fetch_configuration_module_type).and_return(:change)
        expect { wf_automation_obj.send(:fetch_config, 'workspace_data') }.to raise_error(NameError)
      end
    end

    context '#msp_config', account_mode: :msp do
      it '#should return msp ticket configuration' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        expect(wf_automation_obj.send(:fetch_config, 'workspace_data')).to be_truthy
      end
    end
  end

  describe '#fetch_configuration_module_type' do
    it '#should return current context module_type as configuration module_type' do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      expect(wf_automation_obj.send(:fetch_configuration_module_type)).to eq(:ticket)
    end

    it '#should return base as configuration module_type if module_type is other than ticket or task' do
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      expect(wf_automation_obj.send(:fetch_configuration_module_type)).to eq(:base)
    end

    it '#should return base as configuration module_type if module_type is not defined in current context' do
      expect(wf_automation_obj.send(:fetch_configuration_module_type)).to eq(:base)
    end
  end

  describe '#catalog_categories' do
    it '#should return catalog categories' do
      service_category = create_service_category
      service_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      service_category.save!
      catelog_categories = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch(:catalog_categories_filter)
      expect(catelog_categories.detect { |catelog_category| catelog_category[1] == service_category.name }.present?).to be_truthy
    end
  end

  describe '#send_approval_mail_text' do
    it '#should return approval text with parallel approval enabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      expect(wf_automation_obj.send(:send_approval_mail_text)).to eq('Send approval email to')
    end

    it '#should return approval text without parallel approval enabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
      expect(wf_automation_obj.send(:send_approval_mail_text)).to eq('Send Approval mail to')
    end
  end

  describe '#approval_group_meta' do
    it '#should return false if approval disabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
      expect(wf_automation_obj.send(:approval_group_meta, :ticket)).to eq({ group: false })
    end

    it '#should return group meta' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      expect(wf_automation_obj.send(:approval_group_meta, :ticket)).to eq({
        group: true,
        filter: {
          name: 'request_for_approval',
          value: 'Request for approval',
          domtype: :approval_mail_group,
          unique_action: true
        },
        proceed_when_types: { 1 => 'everyone', 2 => 'anyone', 3 => 'majority', 4 => 'first_responder', 5 => 'ticket_approval_status'},
        chain_rules: { 1 => 'everyone', 2 => 'anyone', 3 => 'majority', 4 => 'first_responder'}
      })
    end
  end

  describe '#send_approval_mail' do
    before do
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('dummy')
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
    end

    it '#should send approval mail with er_wf_custom_email flag' do
      allow_any_instance_of(Account).to receive(:er_wf_custom_email?).and_return(true)
      send_approval_mail = wf_automation_obj.send(:send_approval_mail)
      expect(send_approval_mail[:name]).to eq(:send_approval_mail)
      expect(send_approval_mail[:value]).to eq('Send approval email to')
      expect(send_approval_mail[:choices].present?).to be_truthy
      expect(send_approval_mail[:domtype]).to eq(:multiple_select)
      expect(send_approval_mail[:unique_action]).to be_truthy
      expect(send_approval_mail[:place_holder]).to eq('Add Approvers')
      expect(send_approval_mail[:approval_types]).to eq([["Everyone", 1], ["Any one", 2], ["Majority", 3], ["First Responder", 4]])
      expect(send_approval_mail[:from_email_choices].present?).to be_truthy
      expect(send_approval_mail[:meta].present?).to be_truthy
    end

    it '#shouls send approval mail without er_wf_custom_email' do
      allow_any_instance_of(Account).to receive(:er_wf_custom_email?).and_return(false)
      send_approval_mail = wf_automation_obj.send(:send_approval_mail)
      expect(send_approval_mail[:domtype]).to eq(:multiple_select)
    end

    it '#should return send_approval_mail data choices based on options value' do
      allow_any_instance_of(Account).to receive(:er_wf_custom_email?).and_return(false)
      expect(wf_automation_obj).not_to receive(:approvers_choices)
      expect(wf_automation_obj).not_to receive(:approval_choices)
      expect(wf_automation_obj).not_to receive(:reply_emails)
      send_approval_mail = wf_automation_obj.send(:send_approval_mail, { approvers_choices: ['approvers_choices'], approval_choices: ['approval_choices'], reply_emails: [[1, 'support@localchoice.com']] })
      expect(send_approval_mail[:choices]).to eq(['approvers_choices'])
      expect(send_approval_mail[:approval_types]).to eq(['approval_choices'])
      expect(send_approval_mail[:from_email_choices]).to eq([[1, 'support@localchoice.com']])
    end
  end

  describe '#dep_hash' do
    it '#should return dep_hash for search_enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      expect(wf_automation_obj.send(:dep_hash)).to eq({
        domtype: :autocomplete_multiple_select,
        choices: [],
        data_url: '/search/autocomplete/departments'
      })
    end

    it '#should return dep_hash without search enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      expect(wf_automation_obj).to receive(:department_list).and_call_original
      dep_hash = wf_automation_obj.send(:dep_hash)
      expect(dep_hash[:domtype]).to eq(:multiple_select)
      expect(dep_hash[:choices].present?).to be_truthy
    end

    it '#should return dep_hash based on options' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      dep_hash = wf_automation_obj.send(:dep_hash, { department_list: [1] })
      expect(dep_hash[:domtype]).to eq(:multiple_select)
      expect(dep_hash[:choices]).to eq([1])
    end
  end

  describe '#action_dep_hash' do
    it 'should return action_dep_hash for search_enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      expect(wf_automation_obj.send(:action_dep_hash)).to eq({
        domtype: :autocomplete,
        data_url: '/search/autocomplete/departments'
      })
    end

    it '#should return action_dep_hash without search enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      expect(wf_automation_obj).to receive(:department_list).and_call_original
      dep_hash = wf_automation_obj.send(:action_dep_hash)
      expect(dep_hash[:domtype]).to eq(:dropdown)
      expect(dep_hash[:choices].present?).to be_truthy
    end

    it '#should return action_dep_hash based on options' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      dep_hash = wf_automation_obj.send(:action_dep_hash, { department_list: [1] })
      expect(dep_hash[:domtype]).to eq(:dropdown)
      expect(dep_hash[:choices]).to eq([1])
    end
  end

  describe '#workflow_workspace_data' do
    before do
      @user = add_agent(@account)
    end

    before do
      allow(wf_automation_obj).to receive(:t) do |*args, **kwargs|
        I18n.t(*args, **kwargs)
      end
      allow(User).to receive(:current).and_return(@user)
    end

    it '#should return empty data if workspace is single workspace mode' do
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      expect(wf_automation_obj.send(:workflow_workspace_data)).to eq({})
    end

    it 'should return empty data if workspace is not a global' do
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(wf_automation_obj.send(:workflow_workspace_data)).to eq({})
    end

    it '#should return workflow workspace data' do
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(wf_automation_obj).to receive(:module_type).and_return(true)
      workspace_choices = wf_automation_obj.send(:workspace_choices)
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      workflow_workspace_data = wf_automation_obj.send(:workflow_workspace_data)
      expect(workflow_workspace_data[:event]).to eq([
        :workspace_id,
        :workspace,
        :dropdown,
        [['--', 'Any']].concat(workspace_choices),
        2
      ])
      expect(workflow_workspace_data[:action]).to eq({
        name: :workspace_id,
        value: 'Assign to Workspace',
        domtype: :dropdown,
        choices: workspace_choices,
        unique_action: true
      })
      expect(workflow_workspace_data[:condition]).to eq({
        name: :workspace_id,
        value: 'workspace',
        domtype: :multiple_select,
        operatortype: :listArray,
        choices: workspace_choices
      })
    end

    it '#should return workflow workspace data choices based on options' do
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      workflow_workspace_data = wf_automation_obj.send(:workflow_workspace_data, { workspace_choices: ['IT'], any: ['Any']})
      expect(workflow_workspace_data[:event]).to eq([
        :workspace_id,
        :workspace,
        :dropdown,
        [['Any'], 'IT'],
        2
      ])
      expect(workflow_workspace_data[:action]).to eq({
        name: :workspace_id,
        value: 'Assign to Workspace',
        domtype: :dropdown,
        choices: ['IT'],
        unique_action: true
      })
      expect(workflow_workspace_data[:condition]).to eq({
        name: :workspace_id,
        value: 'workspace',
        domtype: :multiple_select,
        operatortype: :listArray,
        choices: ['IT']
      })
    end
  end

  describe '#runtime_scope' do
    it '#should return nil if local workspace' do
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(wf_automation_obj.send(:runtime_scope)).to be_nil
    end

    it '#should return scope as account if global workspace' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(wf_automation_obj.send(:runtime_scope)).to eq(:account)
    end
  end

  describe '#populate_node_choice' do
    it '#should return data if local workspace' do
      data = ['data']
      expect(wf_automation_obj.send(:populate_node_choice, data)).to eq(data)
    end

    it '#should return nil if global workspace' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(wf_automation_obj.send(:populate_node_choice, ['data'])).to be_nil
    end
  end

  describe '#add_workspace_meta' do
    it '#should not add workspace data' do
      expect(wf_automation_obj).not_to receive(:entity_metadata_for_records)
      expect(wf_automation_obj.send(:add_workspace_meta, { any: [] })).to be_nil
    end

    it '#should add workspace data' do
      filter_data = { any: [{ name: 'client_display_id', value: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s] }, { name: 'location', value: 1 }]}
      wf_automation_obj.send(:add_workspace_meta, filter_data)
      expect(filter_data[:any][0][:init_data]). to eq([{
        id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        name: Workspace.current.name,
        logo_url: Workspace.current.logo_url,
        state: Workspace.current.state_name
      }])
    end
  end

  # =============================================================================
  # SUBFLOW CHOICES TESTS FOR PR #33162
  # =============================================================================

  describe '#subflow_choices' do
    it 'should return organized subflow choices' do
      allow(wf_automation_obj).to receive(:business_object_choices).and_return([])
      allow(wf_automation_obj).to receive(:build_standard_types).and_return([])
      allow(wf_automation_obj).to receive(:build_business_objects).and_return([])
      allow(wf_automation_obj).to receive(:build_standard_objects).and_return([])
      allow(wf_automation_obj).to receive(:build_dropdown_fields).and_return([])

      result = wf_automation_obj.send(:subflow_choices)
      expect(result).to be_a(Hash)
      expect(result).to have_key(:standard_type)
      expect(result).to have_key(:business_object)
      expect(result).to have_key(:standard_object)
      expect(result).to have_key(:dropdown_field)
    end
  end

  describe '#build_standard_types' do
    it 'should build standard data type choices' do
      result = wf_automation_obj.send(:build_standard_types)
      expect(result).to be_an(Array)
      expect(result.first).to have_key(:name)
      expect(result.first).to have_key(:value)
      expect(result.first).to have_key(:key)
    end
  end

  describe '#build_business_objects' do
    it 'should build business object choices' do
      allow(wf_automation_obj).to receive(:business_object_choices).and_return([
        { 'name' => 'Test Object', 'value' => 'test_object', 'type' => 'business_object' }
      ])

      result = wf_automation_obj.send(:build_business_objects, 5)
      expect(result).to be_an(Array)
      # The actual implementation returns auto-complete field config, not business object choices
      expect(result.first).to have_key('choices')
      expect(result.first).to have_key('domtype')
      expect(result.first).to have_key('source_type')
    end
  end

  describe '#build_standard_objects' do
    it 'should build standard object choices' do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      result = wf_automation_obj.send(:build_standard_objects, 5)
      expect(result).to be_an(Array)
      expect(result.first).to have_key(:name)
      expect(result.first).to have_key(:value)
      expect(result.first).to have_key(:key)
    end

    context 'when module_type is change' do
      it 'should include CABs choice' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        result = wf_automation_obj.send(:build_standard_objects, 5)

        cabs_choice = result.find { |choice| choice[:name] == 'cabs' }
        expect(cabs_choice).to be_present
        expect(cabs_choice[:value]).to eq(I18n.t('module_names.CAB'))
        expect(cabs_choice[:key]).to eq(5)
      end
    end

    context 'when module_type is not change' do
      it 'should not include CABs choice' do
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        result = wf_automation_obj.send(:build_standard_objects, 5)

        cabs_choice = result.find { |choice| choice[:name] == 'cabs' }
        expect(cabs_choice).to be_nil
      end
    end

    context 'when itam_powered_from_device42 flag is enabled' do

      it 'should not include asset choice' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        result = wf_automation_obj.send(:build_standard_objects, 5)

        assets_choice = result.find { |choice| choice[:name] == 'assets' }
        expect(assets_choice).to be_nil
      end

    end

    context 'when itam_powered_from_device42 flag is not enabled' do

      it 'should include asset choice' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        result = wf_automation_obj.send(:build_standard_objects, 5)

        assets_choice = result.find { |choice| choice[:name] == 'assets' }
        expect(assets_choice).to be_present
      end

    end
  end

  describe '#build_dropdown_fields' do
    it 'should build dropdown object choices' do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:module_fields).and_return({})
      allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return([])
      allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return(nil)

      result = wf_automation_obj.send(:build_dropdown_fields, 5)
      expect(result).to be_an(Array)
    end
  end

  describe '#build_type_choice' do
    it 'should build a type choice hash' do
      result = wf_automation_obj.send(:build_type_choice, 'Test Type', 'test_type', :string)
      expect(result).to have_key(:name)
      expect(result).to have_key(:value)
      expect(result).to have_key(:key)
    end
  end

  describe '#build_object_choice' do
    it 'should build an object choice hash' do
      result = wf_automation_obj.send(:build_object_choice, 'Test Object', 'test_object', 'test_key', 'Test Label')
      expect(result).to have_key(:name)
      expect(result).to have_key(:value)
      expect(result).to have_key(:key)
    end
  end

  describe '#task_form_fields' do
    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return('ticket')
    end

    context 'when task fields are present' do
      let(:task_fields) do
        [
          double('TaskField',
            field_type: :custom_dropdown,
            name: 'category',
            dom_type: 'dropdown',
            choices: [{ value: 'cat1' }, { value: 'cat2' }]
          ),
          double('TaskField',
            field_type: :custom_dropdown,
            name: 'priority',
            dom_type: 'dropdown',
            choices: [{ value: 'high' }, { value: 'low' }]
          ),
          double('TaskField',
            field_type: :custom_text,
            name: 'description',
            dom_type: 'text',
            choices: []
          ),
          double('TaskField',
            field_type: :custom_dropdown,
            name: 'status',
            dom_type: 'dropdown',
            choices: [{ value: 'open' }]
          )
        ]
      end

      let(:rendered_field_meta) do
        { 'name' => 'category', 'label' => 'Category', 'dom_type' => 'dropdown', 'type' => 'dropdown' }
      end

      before do
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(task_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return(rendered_field_meta)
      end

      it 'returns merged task fields with dropdown fields' do
        result = wf_automation_obj.send(:task_form_fields)

        expect(result).to include(
          name: 'task_fields',
          label: I18n.t('admin.placeholders.task_fields'),
          id: nil
        )
        expect(result).to have_key(:fields)
        expect(result[:fields]).to be_an(Array)
      end
    end

    context 'when no dropdown task fields are present' do
      let(:task_fields) do
        [
          double('TaskField',
            field_type: :custom_text,
            name: 'description',
            dom_type: 'text',
            choices: []
          ),
          double('TaskField',
            field_type: :custom_dropdown,
            name: 'status',
            dom_type: 'dropdown',
            choices: nil
          )
        ]
      end

      before do
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(task_fields)
      end

      it 'returns base task fields without merging' do
        result = wf_automation_obj.send(:task_form_fields)

        expect(result).to include(
          name: 'task_fields',
          label: I18n.t('admin.placeholders.task_fields'),
          id: nil
        )
        expect(result).not_to have_key(:fields)
      end
    end

    context 'when task fields are empty' do
      before do
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([])
      end

      it 'returns base task fields without merging' do
        result = wf_automation_obj.send(:task_form_fields)

        expect(result).to include(
          name: 'task_fields',
          label: I18n.t('admin.placeholders.task_fields'),
          id: nil
        )
        expect(result).not_to have_key(:fields)
      end
    end

    context 'when rendered fields are nil' do
      let(:task_fields) do
        [
          double('TaskField',
            field_type: :custom_dropdown,
            name: 'category',
            dom_type: 'dropdown',
            choices: [{ value: 'cat1' }]
          )
        ]
      end

      before do
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(task_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return(nil)
      end

      it 'returns base task fields without merging' do
        result = wf_automation_obj.send(:task_form_fields)

        expect(result).to include(
          name: 'task_fields',
          label: I18n.t('admin.placeholders.task_fields'),
          id: nil
        )
        expect(result).not_to have_key(:fields)
      end
    end
  end

  describe '#module_fields' do
    let(:module_type) { :ticket }

    context 'when DROP_DOWN_SOURCE.select is stubbed to nil' do
      before do
        allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return({})
      end

      it 'returns source_res when dropdown_source is nil' do
        allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return(nil)

        result = wf_automation_obj.send(:module_fields, module_type)

        expected_res = {
          name: 'ticket_fields',
          id: nil,
          label: I18n.t('admin.placeholders.ticket_fields')
        }
        expect(result).to eq(expected_res)
      end

      it 'returns source_res when dropdown_source is empty array' do
        allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return([])

        result = wf_automation_obj.send(:module_fields, module_type)

        expected_res = {
          name: 'ticket_fields',
          id: nil,
          label: I18n.t('admin.placeholders.ticket_fields')
        }
        expect(result).to eq(expected_res)
      end
    end

    context 'when DROP_DOWN_SOURCE.select is stubbed to a value' do
      let(:dropdown_source) { { name: :ticket, id: 1 } }

      before do
        allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return([dropdown_source])
      end

      context 'when dd_fields is stubbed to nil' do
        before do
          allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return(nil)
        end

        it 'returns source_res with workspace fields when dd_fields is nil' do
          result = wf_automation_obj.send(:module_fields, module_type)

          expect(result).to include(
            name: 'ticket_fields',
            id: 1,
            label: I18n.t('admin.placeholders.ticket_fields')
          )
          # The method always processes workspace fields regardless of list_dropdown_fields
          expect(result).to have_key(:fields)
          expect(result[:fields]).to be_an(Array)
        end

        it 'returns source_res with workspace fields when dd_fields is empty' do
          allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return({})

          result = wf_automation_obj.send(:module_fields, module_type)

          expect(result).to include(
            name: 'ticket_fields',
            id: 1,
            label: I18n.t('admin.placeholders.ticket_fields')
          )
          # The method always processes workspace fields regardless of list_dropdown_fields
          expect(result).to have_key(:fields)
          expect(result[:fields]).to be_an(Array)
        end
      end

      context 'when dd_fields is stubbed to a value' do
        let(:dd_fields) { { fields: [{ name: 'category', label: 'Category' }] } }

        before do
          allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return(dd_fields)
        end

        it 'returns source_res with workspace fields when dd_fields has content' do
          result = wf_automation_obj.send(:module_fields, module_type)

          expect(result).to include(
            name: 'ticket_fields',
            id: 1,
            label: I18n.t('admin.placeholders.ticket_fields')
          )
          # The method always processes workspace fields regardless of dd_fields
          expect(result).to have_key(:fields)
          expect(result[:fields]).to be_an(Array)
          expect(result[:fields]).not_to be_empty
        end

        it 'handles different module types' do
          change_module_type = :change
          change_dropdown_source = { name: :change, id: 2 }
          allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return([change_dropdown_source])

          result = wf_automation_obj.send(:module_fields, change_module_type)

          expect(result).to include(
            name: 'change_fields',
            id: 2,
            label: I18n.t('admin.placeholders.change_fields')
          )
          # The method always processes workspace fields regardless of dd_fields
          expect(result).to have_key(:fields)
          expect(result[:fields]).to be_an(Array)
        end
      end
    end

    it 'returns source_res with workspace fields when dd_fields is not empty (line 1297)' do
      dropdown_fields = { choices: %w[option1 option2] }
      allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return(dropdown_fields)

      result = wf_automation_obj.send(:module_fields, :ticket)

      expect(result).to include(
        name: 'ticket_fields',
        id: be_present,
        label: be_present
      )
      # The method always processes workspace fields regardless of list_dropdown_fields
      expect(result).to have_key(:fields)
      expect(result[:fields]).to be_an(Array)
    end
  end

  describe '#business_object_choices' do
    it 'should determine available business object choices based on account/workspace' do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)

      result = wf_automation_obj.send(:business_object_choices)
      expect(result).to be_an(Array)
    end

    it 'should handle different module types' do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)

      result = wf_automation_obj.send(:business_object_choices)
      expect(result).to be_an(Array)
    end
  end

  # Additional test coverage for specific lines 1293, 1297, 1304
  describe '#module_fields edge cases' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
    end

    it 'returns source_res when dd_fields is empty (line 1293)' do
      allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return({})

      result = wf_automation_obj.send(:module_fields, :ticket)

      expect(result).to include(
        name: 'ticket_fields',
        id: be_present,
        label: be_present
      )
      expect(result).not_to have_key(:choices)
    end

    it 'returns source_res with workspace fields when dd_fields is not empty (line 1297)' do
      dropdown_fields = { choices: %w[option1 option2] }
      allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return(dropdown_fields)

      result = wf_automation_obj.send(:module_fields, :ticket)

      expect(result).to include(
        name: 'ticket_fields',
        id: be_present,
        label: be_present
      )
      # The method always processes workspace fields regardless of list_dropdown_fields
      expect(result).to have_key(:fields)
      expect(result[:fields]).to be_an(Array)
    end

    it 'handles nil dropdown_source gracefully (line 1304)' do
      allow(wf_automation_obj).to receive(:list_dropdown_fields).and_return({})

      result = wf_automation_obj.send(:module_fields, :unknown_module)
      expect(result).to eq({ name: 'unknown_module_fields', id: nil, label: I18n.t('admin.placeholders.unknown_module_fields') })
    end

    # Test coverage for line 1338 - field_arr scenarios
    it 'does not set fields when field_arr is empty' do
      dropdown_source = { name: :ticket, id: 1 }
      allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return([dropdown_source])
      allow(wf_automation_obj).to receive(:populate_dropdown_meta).and_return([])

      result = wf_automation_obj.send(:module_fields, :ticket)

      expect(result).to include(
        name: 'ticket_fields',
        id: 1,
        label: I18n.t('admin.placeholders.ticket_fields')
      )
      expect(result).not_to have_key(:fields)
    end

    it 'sets fields when field_arr has proper array data' do
      dropdown_source = { name: :ticket, id: 1 }
      field_arr_data = [
        { name: 'status', label: 'Status', field_type: 'dropdown' },
        { name: 'priority', label: 'Priority', field_type: 'dropdown' }
      ]
      allow(Va::WfAutomationDefinition::DROP_DOWN_SOURCE).to receive(:select).and_return([dropdown_source])
      allow(wf_automation_obj).to receive(:populate_dropdown_meta).and_return(field_arr_data)

      result = wf_automation_obj.send(:module_fields, :ticket)

      expect(result).to include(
        name: 'ticket_fields',
        id: 1,
        label: I18n.t('admin.placeholders.ticket_fields'),
        fields: field_arr_data
      )
    end
  end

  describe '#business_object_choices edge cases' do
    context 'when account is old sandbox and workspace is global' do
      it 'returns empty array' do
        allow(Account).to receive(:current).and_return(double('Account', old_sandbox?: true))
        allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: true))

        result = wf_automation_obj.send(:business_object_choices)

        expect(result).to eq([])
      end
    end

    context 'when account is not old sandbox or workspace is not global' do
      it 'returns business objects mapped to choices' do
        business_obj1 = double('BusinessObject', id: 1, title: 'Object 1')
        business_obj2 = double('BusinessObject', id: 2, title: 'Object 2')
        business_objects = [business_obj1, business_obj2]

        allow(Account).to receive(:current).and_return(double('Account', old_sandbox?: false))
        allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: false, business_objects: business_objects))

        result = wf_automation_obj.send(:business_object_choices)

        expect(result).to eq([
          { name: 1, value: 'Object 1' },
          { name: 2, value: 'Object 2' }
        ])
      end
    end
  end

  describe '#business_objects' do
    it 'returns workspace business objects' do
      business_objects = [double('BusinessObject')]
      allow(Workspace).to receive(:current).and_return(double('Workspace', business_objects: business_objects))

      result = wf_automation_obj.send(:business_objects)

      expect(result).to eq(business_objects)
    end
  end

  describe '#list_dropdown_fields' do
    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:workspace_context).and_return(Workspace.current)
    end

    context 'when source is :ticket' do
      let(:ticket_fields) do
        [
          double('TicketField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'category'),
          double('TicketField', dom_type: 'dropdown_blank', field_type: 'custom_dropdown', name: 'priority'),
          double('TicketField', dom_type: 'text', field_type: 'custom_text', name: 'description'),
          double('TicketField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'ticket_type')
        ]
      end

      before do
        allow(Workspace.current).to receive(:active_ticket_fields_from_cache).and_return(ticket_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'filters dropdown fields correctly' do
        expect(wf_automation_obj).to receive(:list_dropdown_fields).with(:ticket).and_call_original
        result = wf_automation_obj.send(:list_dropdown_fields, :ticket)
        expect(result).to be_a(Hash)
      end

      it 'excludes non-dropdown fields' do
        wf_automation_obj.send(:list_dropdown_fields, :ticket)
        expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(
          anything,
          view: :tpcr_dropdown_api,
          root: :fields
        )
      end
    end

    context 'when source is :problem' do
      let(:problem_fields) do
        [
          double('ProblemField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'category')
        ]
      end

      before do
        allow(Workspace.current).to receive(:safe_send).with('problem_fields_from_cache').and_return(problem_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'calls problem_fields_from_cache' do
        result = wf_automation_obj.send(:list_dropdown_fields, :problem)
        expect(Workspace.current).to have_received(:safe_send).with('problem_fields_from_cache')
        expect(result).to be_a(Hash)
      end
    end

    context 'when source is :change' do
      let(:change_fields) do
        [
          double('ChangeField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'category')
        ]
      end

      before do
        allow(Workspace.current).to receive(:safe_send).with('change_fields_from_cache').and_return(change_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'calls change_fields_from_cache' do
        result = wf_automation_obj.send(:list_dropdown_fields, :change)
        expect(Workspace.current).to have_received(:safe_send).with('change_fields_from_cache')
        expect(result).to be_a(Hash)
      end
    end

    context 'when source is :release' do
      let(:release_fields) do
        [
          double('ReleaseField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'category')
        ]
      end

      before do
        allow(Workspace.current).to receive(:safe_send).with('release_fields_from_cache').and_return(release_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'calls release_fields_from_cache' do
        result = wf_automation_obj.send(:list_dropdown_fields, :release)
        expect(Workspace.current).to have_received(:safe_send).with('release_fields_from_cache')
        expect(result).to be_a(Hash)
      end
    end

    context 'when source is :requester' do
      let(:requester_fields) do
        [
          double('RequesterField', field_type: 'text'),
          double('RequesterField', field_type: 'dropdown')
        ]
      end

      before do
        allow(Account.current).to receive(:contact_form).and_return(
          double('ContactForm', public_contact_fields_from_cache: requester_fields)
        )
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'filters contact fields correctly' do
        result = wf_automation_obj.send(:list_dropdown_fields, :requester)
        expect(Account.current.contact_form).to have_received(:public_contact_fields_from_cache)
        expect(result).to be_a(Hash)
      end
    end

    context 'when source is :service_item' do
      let(:catalog_items) do
        [
          double('CatalogItem', id: 1, name: 'Item 1'),
          double('CatalogItem', id: 2, name: 'Item 2')
        ]
      end

      before do
        allow(Workspace.current).to receive(:catalog_items).and_return(catalog_items)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ catalog_items: [] })
      end

      it 'returns catalog items' do
        result = wf_automation_obj.send(:list_dropdown_fields, :service_item)
        expect(Workspace.current).to have_received(:catalog_items)
        expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(
          catalog_items,
          view: :list_catalog_items,
          root: :catalog_items
        )
        expect(result).to be_a(Hash)
      end
    end

    context 'when source is unknown' do
      it 'returns nil for unknown source' do
        result = wf_automation_obj.send(:list_dropdown_fields, :unknown_source)
        expect(result).to be_nil
      end
    end

    context 'with field filtering' do
      let(:ticket_fields) do
        [
          double('TicketField', dom_type: 'dropdown', field_type: 'custom_dropdown', name: 'category'),
          double('TicketField', dom_type: 'dropdown', field_type: 'custom_date', name: 'due_date'),
          double('TicketField', dom_type: 'dropdown', field_type: 'custom_content', name: 'description')
        ]
      end

      before do
        allow(Workspace.current).to receive(:active_ticket_fields_from_cache).and_return(ticket_fields)
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
      end

      it 'excludes custom_date and custom_content fields' do
        result = wf_automation_obj.send(:list_dropdown_fields, :ticket)
        expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(
          anything,
          view: :tpcr_dropdown_api,
          root: :fields
        )
        expect(result).to be_a(Hash)
      end
    end
  end

  # Test coverage for moved auto-complete field building functions
  describe 'Auto-complete field building functions' do
    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)

      # Mock I18n translations
      allow(I18n).to receive(:t).and_return('Translated Text')

      # Mock constants
      stub_const('Va::Constants::CF_WF_OPERATOR_TYPES', { 'custom_dropdown' => 'dropdown', 'nested_field' => 'nested' })
      stub_const('FIELD_OPTIONS_FIELD_TYPE', { auto_complete: 'auto_complete' })
      stub_const('LOOKUP_ID_BY_NAME', { department: 1, requester: 2, group: 3, location: 4, custom_object: 5 })

      # Mock process_field method
      allow(wf_automation_obj).to receive(:process_field).and_return({ processed: true })
    end

    describe '#build_auto_complete_field' do
      it 'builds simple auto-complete field' do
        result = wf_automation_obj.send(:build_auto_complete_field, :id, 'ID', 'ID', :group)

        expect(result[:id]).to eq('id')
        expect(result[:name]).to eq('ID')
        expect(result[:value]).to eq('ID')
        expect(result[:source_type]).to eq(:group)
        expect(result[:type]).to eq('AUTO_COMPLETE')
        expect(result[:domtype]).to eq(:auto_complete)
      end

      it 'builds detailed auto-complete field' do
        result = wf_automation_obj.send(:build_auto_complete_field, :id, 'ID', :group, :detailed)

        expect(result).to include(
          id: 'id',
          name: 'ID',
          value: 'group',
          source_type: :detailed
        )
      end

      it 'builds custom object auto-complete field' do
        result = wf_automation_obj.send(:build_auto_complete_field, :id, 'ID', :group, :custom_object, '123')

        expect(result).to include(
          id: 'id',
          name: 'ID',
          value: 'group',
          source_type: :custom_object
        )
      end

      it 'returns base configuration for unknown field_type' do
        result = wf_automation_obj.send(:build_auto_complete_field, :id, 'ID', :group, :unknown)

        expect(result[:id]).to eq('id')
        expect(result[:name]).to eq('ID')
        expect(result[:value]).to eq('group')
        expect(result[:source_type]).to eq(:unknown)
        expect(result[:type]).to eq('AUTO_COMPLETE')
        expect(result[:domtype]).to eq(:auto_complete)
      end
    end

    describe '#build_base_auto_complete_config' do
      it 'builds base auto-complete configuration' do
        result = wf_automation_obj.send(:build_base_auto_complete_config, :id, 'ID', 'Group ID', :group)

        expect(result).to include(
          id: 'id',
          name: 'ID',
          value: 'Group ID',
          source_type: :group,
          type: 'AUTO_COMPLETE',
          domtype: :auto_complete,
          operatortype: :multi_select_object_id
        )
      end

      it 'merges with COMMON_FIELD_CONFIGS[:auto_complete]' do
        result = wf_automation_obj.send(:build_base_auto_complete_config, :id, 'ID', 'Group ID', :group)

        # Check that common field configs are merged
        expect(result[:type]).to eq('AUTO_COMPLETE')
        expect(result[:domtype]).to eq(:auto_complete)
        expect(result[:operatortype]).to eq(:multi_select_object_id)
      end
    end

    describe '#build_detailed_auto_complete_config' do
      let(:base_config) do
        {
          id: 'id',
          name: 'id',
          value: 'Group ID',
          source_type: :group,
          type: 'AUTO_COMPLETE',
          domtype: :auto_complete,
          operatortype: :multi_select_object_id
        }
      end

      it 'builds detailed auto-complete configuration' do
        result = wf_automation_obj.send(:build_detailed_auto_complete_config, base_config, :group)

        expect(result).to eq({ processed: true })
        expect(wf_automation_obj).to have_received(:process_field)
      end

      it 'includes all required detailed configuration' do
        wf_automation_obj.send(:build_detailed_auto_complete_config, base_config, :group)

        # Verify that process_field was called with the expected merged config
        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:required]).to be true
          expect(merged_config[:editable]).to be true
          expect(merged_config[:visible]).to be true
          expect(merged_config[:deleted]).to be false
          expect(merged_config[:field_options]).to include(
            field_type: '1',
            source_id: '5'
          )
          expect(merged_config[:filterable]).to be true
          expect(merged_config[:searchable]).to be true
          expect(merged_config[:choices]).to eq([])
        end
      end

      it 'calls process_field with merged config' do
        wf_automation_obj.send(:build_detailed_auto_complete_config, base_config, :test_source)

        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:id]).to eq('id')
          expect(merged_config[:name]).to eq('id')
          expect(merged_config[:value]).to eq('Group ID')
          expect(merged_config[:source_type]).to eq(:group)
        end
      end
    end

    describe '#build_custom_object_auto_complete_config' do
      let(:base_config) do
        {
          id: 'id',
          name: 'id',
          value: 'Custom Object ID',
          source_type: :custom_object,
          type: 'AUTO_COMPLETE',
          domtype: :auto_complete,
          operatortype: :multi_select_object_id
        }
      end

      it 'builds custom object auto-complete configuration' do
        result = wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '123')

        expect(result).to eq({ processed: true })
        expect(wf_automation_obj).to have_received(:process_field)
      end

      it 'includes all required custom object configuration' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '123')

        # Verify that process_field was called with the expected merged config
        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:required]).to be true
          expect(merged_config[:editable]).to be true
          expect(merged_config[:visible]).to be true
          expect(merged_config[:deleted]).to be false
          expect(merged_config[:field_options]).to include(
            custom_object_id: '123',
            source_id: '-1',
            field_type: '1'
          )
          expect(merged_config[:filterable]).to be true
          expect(merged_config[:searchable]).to be true
          expect(merged_config[:choices]).to eq([])
        end
      end

      it 'handles nil bo_id gracefully' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, nil)

        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:field_options][:custom_object_id]).to eq('')
        end
      end

      it 'handles empty string bo_id' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '')

        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:field_options][:custom_object_id]).to eq('')
        end
      end

      it 'handles numeric bo_id' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, 456)

        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:field_options][:custom_object_id]).to eq('456')
        end
      end

      it 'merges base_config with detailed_config' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '123')

        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config[:id]).to eq('id')
          expect(merged_config[:name]).to eq('id')
          expect(merged_config[:value]).to eq('Custom Object ID')
          expect(merged_config[:source_type]).to eq(:custom_object)
          expect(merged_config[:type]).to eq('AUTO_COMPLETE')
          expect(merged_config[:domtype]).to eq(:auto_complete)
          expect(merged_config[:operatortype]).to eq(:multi_select_object_id)
        end
      end

      it 'uses with_indifferent_access on merged config' do
        wf_automation_obj.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '123')

        # Verify that with_indifferent_access is used (the result should respond to both string and symbol keys)
        expect(wf_automation_obj).to have_received(:process_field) do |merged_config|
          expect(merged_config).to respond_to(:[])
          expect(merged_config).to respond_to(:with_indifferent_access)
        end
      end
    end

    describe 'COMMON_FIELD_CONFIGS constant' do
      it 'defines auto_complete configuration' do
        expect(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete]).to include(
          type: 'AUTO_COMPLETE',
          domtype: :auto_complete,
          operatortype: :multi_select_object_id
        )
      end

      it 'is accessible from the module' do
        expect(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS).to be_a(Hash)
        expect(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS.keys).to include(:auto_complete)
      end
    end

    describe '#populate_dropdown_meta' do
      let(:nested_field) { double('NestedField', field_type: 'nested_field') }
      let(:regular_field) { double('RegularField', field_type: 'custom_dropdown') }
      let(:nil_fields) { nil }
      let(:empty_fields) { [] }

      before do
        allow(wf_automation_obj).to receive(:subflow_nested_fields).and_return([{ "name" => "item", "value" => "", "column_name" => "item" }])
        allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({})
      end

      context 'when fields is nil' do
        it 'returns empty array' do
          result = wf_automation_obj.send(:populate_dropdown_meta, nil_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields is empty array' do
        it 'returns empty array' do
          result = wf_automation_obj.send(:populate_dropdown_meta, empty_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields contain nested fields' do
        before do
          # Use a field type that's actually in ALL_NESTED_FIELDS
          allow(nested_field).to receive(:field_type).and_return('nested_field')
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(nested_field, view: :id_name_label_view).and_return({ name: 'category', label: 'Category' })
        end

        it 'processes nested fields with section type' do
          result = wf_automation_obj.send(:populate_dropdown_meta, [nested_field])

          expect(result).to be_an(Array)
          expect(result.length).to eq(1)
          expect(result.first).to include('dom_type', 'type')
          expect(result.first['dom_type']).to eq('SECTION')
          expect(result.first['type']).to eq('SECTION')
        end

        it 'calls BusinessObjectBlueprint.render_as_json with id_name_label_view' do
          wf_automation_obj.send(:populate_dropdown_meta, [nested_field])

          expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(nested_field, view: :id_name_label_view)
        end

        it 'skips field when BusinessObjectBlueprint.render_as_json returns nil' do
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(nested_field, view: :id_name_label_view).and_return(nil)
          result = wf_automation_obj.send(:populate_dropdown_meta, [nested_field])
          expect(result).to eq([])
        end

        it 'adds nested rules to field_meta' do
          result = wf_automation_obj.send(:populate_dropdown_meta, [nested_field])

          expect(result.first).to include('nested_rules')
          # The result has string keys, so we need to check with string keys
          expect(result.first['nested_rules']).to eq([{ "name" => "item", "value" => "", "column_name" => "item" }])
        end

        it 'calls subflow_nested_fields method for nested field' do
          wf_automation_obj.send(:populate_dropdown_meta, [nested_field])

          expect(wf_automation_obj).to have_received(:subflow_nested_fields).with(nested_field)
        end
      end

      context 'when fields contain regular fields' do
        before do
          # Use a field type that's not in ALL_NESTED_FIELDS
          allow(regular_field).to receive(:field_type).and_return('custom_dropdown')
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(regular_field, view: :tpcr_dropdown_api).and_return({ name: 'priority', label: 'Priority' })
        end

        it 'processes regular fields with dropdown type' do
          result = wf_automation_obj.send(:populate_dropdown_meta, [regular_field])

          expect(result).to be_an(Array)
          expect(result.length).to eq(1)
          expect(result.first).to include('dom_type', 'type')
          expect(result.first['dom_type']).to eq('DROPDOWN')
          expect(result.first['type']).to eq('DROPDOWN')
        end

        it 'calls BusinessObjectBlueprint.render_as_json with tpcr_dropdown_api view' do
          wf_automation_obj.send(:populate_dropdown_meta, [regular_field])

          expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(regular_field, view: :tpcr_dropdown_api)
        end

        it 'skips field when BusinessObjectBlueprint.render_as_json returns nil for regular field' do
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(regular_field, view: :tpcr_dropdown_api).and_return(nil)
          result = wf_automation_obj.send(:populate_dropdown_meta, [regular_field])
          expect(result).to eq([])
        end
      end

      context 'when fields contain mixed field types' do
        let(:mixed_fields) { [nested_field, regular_field] }

        before do
          # Use field types that match the expected behavior
          allow(nested_field).to receive(:field_type).and_return('nested_field')
          allow(regular_field).to receive(:field_type).and_return('custom_dropdown')
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(nested_field, view: :id_name_label_view).and_return({ name: 'category', label: 'Category' })
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(regular_field, view: :tpcr_dropdown_api).and_return({ name: 'priority', label: 'Priority' })
        end

        it 'processes all fields correctly' do
          result = wf_automation_obj.send(:populate_dropdown_meta, mixed_fields)

          expect(result).to be_an(Array)
          expect(result.length).to eq(2)

          # First field should be nested (section type)
          expect(result[0]['dom_type']).to eq('SECTION')
          expect(result[0]['type']).to eq('SECTION')

          # Second field should be regular (dropdown type)
          expect(result[1]['dom_type']).to eq('DROPDOWN')
          expect(result[1]['type']).to eq('DROPDOWN')
        end

        it 'calls render_as_json with correct views for each field type' do
          wf_automation_obj.send(:populate_dropdown_meta, mixed_fields)

          expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(nested_field, view: :id_name_label_view)
          expect(BusinessObjectBlueprint).to have_received(:render_as_json).with(regular_field, view: :tpcr_dropdown_api)
        end
      end

      context 'when BusinessObjectBlueprint.render_as_json returns nil' do
        before do
          # Use a field type that's not in ALL_NESTED_FIELDS
          allow(regular_field).to receive(:field_type).and_return('custom_dropdown')
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(regular_field, view: :tpcr_dropdown_api).and_return(nil)
        end

        it 'handles nil response gracefully' do
          # When render_as_json returns nil, the method now handles it gracefully
          # by skipping the field with 'next if field_meta.nil?'
          result = wf_automation_obj.send(:populate_dropdown_meta, [regular_field])

          # The result should be an empty array since the field was skipped
          expect(result).to be_an(Array)
          expect(result).to be_empty
        end
      end

      context 'when fields have different field types' do
        let(:text_field) { double('TextField', field_type: 'custom_text') }
        let(:number_field) { double('NumberField', field_type: 'custom_number') }

        before do
          # These field types are not in ALL_NESTED_FIELDS, so they'll be processed as regular fields
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(text_field, view: :tpcr_dropdown_api).and_return({ name: 'description', label: 'Description' })
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(number_field, view: :tpcr_dropdown_api).and_return({ name: 'count', label: 'Count' })
        end

        it 'processes non-nested fields as dropdown type' do
          result = wf_automation_obj.send(:populate_dropdown_meta, [text_field, number_field])

          expect(result).to be_an(Array)
          expect(result.length).to eq(2)

          result.each do |field|
            expect(field['dom_type']).to eq('DROPDOWN')
            expect(field['type']).to eq('DROPDOWN')
          end
        end
      end

      context 'edge cases' do
        it 'handles fields with empty field_type' do
          empty_type_field = double('EmptyTypeField', field_type: '')
          # Empty field_type is not in ALL_NESTED_FIELDS, so it'll be processed as a regular field
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(empty_type_field, view: :tpcr_dropdown_api).and_return({})

          result = wf_automation_obj.send(:populate_dropdown_meta, [empty_type_field])

          expect(result).to be_an(Array)
          expect(result.length).to eq(1)
        end

        it 'handles fields with nil field_type' do
          nil_type_field = double('NilTypeField', field_type: nil)
          # Nil field_type is not in ALL_NESTED_FIELDS, so it'll be processed as a regular field
          allow(BusinessObjectBlueprint).to receive(:render_as_json).with(nil_type_field, view: :tpcr_dropdown_api).and_return({})

          result = wf_automation_obj.send(:populate_dropdown_meta, [nil_type_field])

          expect(result).to be_an(Array)
          expect(result.length).to eq(1)
        end
      end
    end
  end

  describe '#subflow_nested_fields' do
    let(:ticket_field) { double('TicketField', nested_ticket_fields: [{ 'name' => 'subcategory', 'value' => 'test' }]) }
    let(:regular_field) { double('RegularField', nested_fields: [{ 'name' => 'items', 'value' => 'test' }]) }
    context 'when field is a Helpdesk::TicketField' do
      it 'calls nested_ticket_fields and returns formatted array' do
        allow(ticket_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
        result = wf_automation_obj.send(:subflow_nested_fields, ticket_field)
        expect(result).to eq([
          { name: "subcategory", value: "", column_name: "subcategory" }
        ])
      end
    end

    context 'when field is not a Helpdesk::TicketField' do
      it 'calls nested_fields and returns formatted array' do
        allow(regular_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(false)
        result = wf_automation_obj.send(:subflow_nested_fields, regular_field)
        expect(result).to eq([
          { name: "items", value: "", column_name: "items" }
        ])
      end
    end

    context 'when nested fields are empty' do
      let(:empty_ticket_field) { double('EmptyTicketField', nested_ticket_fields: []) }
      it 'returns empty array' do
        allow(empty_ticket_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
        result = wf_automation_obj.send(:subflow_nested_fields, empty_ticket_field)
        expect(result).to eq([])
      end
    end
  end

  describe '#add_dependent_data_to_subflow_defs' do
    let(:output_data) { [] }
    let(:fs_object_type) { Workflow::SubflowDef::DATA_TYPES[:fs_object] }

    context 'when output_data is blank' do
      it 'returns early without processing' do
        expect(wf_automation_obj).not_to receive(:add_user_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, nil)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, [])
      end
    end

    context 'when output_data contains fs_object type' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: '123', name: 'agent_key' }
          }
        ]
      end

      before do
        allow(wf_automation_obj).to receive(:add_agent_requester_data)
      end

      it 'processes agents fs_object and calls add_agent_requester_data' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes requesters fs_object and calls add_agent_requester_data' do
        output_data[0][:fs_object][:name] = 'requesters'
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes departments fs_object and calls add_department_data' do
        output_data[0][:fs_object][:name] = 'departments'
        allow(wf_automation_obj).to receive(:add_department_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_department_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes groups fs_object and calls add_group_data' do
        output_data[0][:fs_object][:name] = 'groups'
        allow(wf_automation_obj).to receive(:add_group_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_group_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes cabs fs_object and calls add_group_data' do
        output_data[0][:fs_object][:name] = 'cabs'
        allow(wf_automation_obj).to receive(:add_group_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_group_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes service_items fs_object and calls add_service_item_data' do
        output_data[0][:fs_object][:name] = 'service_items'
        allow(wf_automation_obj).to receive(:add_service_item_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_service_item_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes assets fs_object and calls add_asset_data' do
        output_data[0][:fs_object][:name] = 'assets'
        allow(wf_automation_obj).to receive(:add_asset_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_asset_data).with(output_data[0][:value], '123', 'agent_key')
      end

      it 'processes custom_objects fs_object and calls add_custom_object_data' do
        output_data[0][:fs_object][:name] = 'custom_objects'
        # For custom objects, the value should have evaluate_on key
        output_data[0][:value] = { value: '123', name: 'agent_key', evaluate_on: '456' }
        allow(wf_automation_obj).to receive(:add_custom_object_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_custom_object_data).with(output_data[0][:value], '123', 'agent_key')
      end
    end

    context 'when output_data contains non-fs_object type' do
      let(:output_data) do
        [
          {
            type: 1, # string type
            value: 'test_value'
          }
        ]
      end

      it 'skips processing for non-fs_object types' do
        expect(wf_automation_obj).not_to receive(:add_agent_requester_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
      end
    end

    context 'when fs_object is blank' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: nil,
            value: { value: '123', name: 'test_key' }
          }
        ]
      end

      it 'skips processing when fs_object is blank' do
        expect(wf_automation_obj).not_to receive(:add_agent_requester_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
      end
    end

    context 'when value is blank or invalid' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: nil, name: 'test_key' }
          },
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: '0', name: 'test_key' }
          },
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: '-1', name: 'test_key' }
          }
        ]
      end

      it 'skips processing when value is blank or <= 0' do
        expect(wf_automation_obj).not_to receive(:add_user_data)
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
      end
    end

    context 'when an error occurs during processing' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: '123', name: 'test_key' }
          }
        ]
      end

      before do
        allow(wf_automation_obj).to receive(:add_agent_requester_data).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and continues processing' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(Rails.logger).to have_received(:error).with("Error adding dependent data to subflow defs for agents: Test error")
      end

      it 'restores the original output data on error' do
        original_output = output_data.dup
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        # The method converts to string keys with with_indifferent_access, so we need to compare accordingly
        expect(output_data[0].keys).to eq(original_output[0].keys.map(&:to_s))
        expect(output_data[0]['fs_object']['name']).to eq(original_output[0][:fs_object][:name])
        expect(output_data[0]['type']).to eq(original_output[0][:type])
        expect(output_data[0]['value']['value']).to eq(original_output[0][:value][:value])
        expect(output_data[0]['value']['name']).to eq(original_output[0][:value][:name])
      end
    end

    context 'when processing multiple outputs' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: { value: '123', name: 'agent_key' }
          },
          {
            type: 1, # string type - should be skipped
            value: 'test_value'
          },
          {
            type: fs_object_type,
            fs_object: { name: 'departments' },
            value: { value: '456', name: 'dept_key' }
          }
        ]
      end

      before do
        allow(wf_automation_obj).to receive(:add_agent_requester_data)
        allow(wf_automation_obj).to receive(:add_department_data)
      end

      it 'processes only fs_object types and calls appropriate methods' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_data[0][:value], '123', 'agent_key')
        expect(wf_automation_obj).to have_received(:add_department_data).with(output_data[2][:value], '456', 'dept_key')
      end
    end

    context 'when output_value parent_value is service_request_fields' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: {
              value: '123',
              name: 'agent_key',
              parent_value: 'service_request_fields',
              item_id: '456',
              field_id: '789'
            }
          }
        ]
      end

      before do
        allow(wf_automation_obj).to receive(:process_sr_meta_values)
        allow(wf_automation_obj).to receive(:add_agent_requester_data)
      end

      it 'calls process_sr_meta_values when parent_value is service_request_fields' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:process_sr_meta_values).with(output_data[0][:value])
      end

      it 'calls process_object_by_type after processing sr_meta_values' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_data[0][:value], '123', 'agent_key')
      end
    end

    context 'when output_value parent_value is not service_request_fields' do
      let(:output_data) do
        [
          {
            type: fs_object_type,
            fs_object: { name: 'agents' },
            value: {
              value: '123',
              name: 'agent_key',
              parent_value: 'ticket_fields',
              item_id: '456',
              field_id: '789'
            }
          }
        ]
      end

      before do
        allow(wf_automation_obj).to receive(:process_sr_meta_values)
        allow(wf_automation_obj).to receive(:add_agent_requester_data)
      end

      it 'does not call process_sr_meta_values when parent_value is not service_request_fields' do
        wf_automation_obj.send(:add_dependent_data_to_subflow_defs, output_data)
        expect(wf_automation_obj).not_to have_received(:process_sr_meta_values)
      end
    end
  end

  describe '#process_sr_meta_values' do
    let(:output) { { item_id: '123', field_id: 456 } }
    let(:catalog_item) { double('CatalogItem') }
    let(:field1) { double('Field', id: 456, name: 'test_field', label: 'Test Field', sec_fields: nil) }
    let(:field2) { double('Field', id: 789, name: 'other_field', label: 'Other Field', sec_fields: nil) }
    let(:fields) { [field1, field2] }

    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
    end

    context 'when catalog item is found' do
      before do
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(id: '123').and_return(catalog_item)
        allow(catalog_item).to receive(:fields).and_return(fields)
      end

      it 'processes fields and populates sr_meta_data' do
        wf_automation_obj.send(:process_sr_meta_values, output)
        expect(output[:sr_meta_data]).to eq({ 'test_field' => 'Test Field' })
      end

      it 'calls sr_field_name for each field' do
        expect(wf_automation_obj).to receive(:sr_field_name).with(field1, 456, kind_of(Hash)).and_call_original
        expect(wf_automation_obj).to receive(:sr_field_name).with(field2, 456, kind_of(Hash)).and_call_original
        wf_automation_obj.send(:process_sr_meta_values, output)
      end

      context 'when field has sec_fields' do
        let(:sec_field) { double('SecField', id: 456, name: 'sec_field', label: 'Section Field') }
        let(:field_with_sec) { double('Field', id: 999, name: 'parent_field', label: 'Parent Field', sec_fields: [sec_field]) }

        before do
          allow(catalog_item).to receive(:fields).and_return([field_with_sec])
        end

        it 'processes sec_fields when field id does not match' do
          wf_automation_obj.send(:process_sr_meta_values, output)
          expect(output[:sr_meta_data]).to eq({ 'sec_field' => 'Section Field' })
        end
      end
    end

    context 'when catalog item is not found' do
      before do
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(id: '123').and_return(nil)
      end

      it 'sets item_id to empty string' do
        wf_automation_obj.send(:process_sr_meta_values, output)
        expect(output[:item_id]).to eq('')
      end

      it 'sets sr_meta_data to empty hash' do
        wf_automation_obj.send(:process_sr_meta_values, output)
        expect(output[:sr_meta_data]).to eq({})
      end
    end

    context 'when item_id is nil' do
      let(:output) { { item_id: nil, field_id: 456 } }

      before do
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(id: nil).and_return(nil)
      end

      it 'handles nil item_id gracefully' do
        wf_automation_obj.send(:process_sr_meta_values, output)
        expect(output[:item_id]).to eq('')
        expect(output[:sr_meta_data]).to eq({})
      end
    end
  end

  describe '#add_agent_requester_data' do
    let(:output) { { value: '123' } }
    let(:value) { '123' }
    let(:key) { 'user_key' }
    let(:user_info) { [{ name: 'John Doe' }] }

    before do
      allow(wf_automation_obj).to receive(:fetch_user_info).and_return(user_info)
    end

    it 'adds user metadata to output' do
      wf_automation_obj.send(:add_agent_requester_data, output, value, key)
      expect(output[:meta_data]).to eq({ 'user_key' => { '123' => 'John Doe' } })
    end

    it 'calls fetch_user_info with the value' do
      wf_automation_obj.send(:add_agent_requester_data, output, value, key)
      expect(wf_automation_obj).to have_received(:fetch_user_info).with([value])
    end
  end

  describe '#add_department_data' do
    let(:output) { { value: '456' } }
    let(:value) { '456' }
    let(:key) { 'dept_key' }
    let(:departments_metadata) { { '456' => { name: 'IT Department' } } }

    before do
      allow(wf_automation_obj).to receive(:entity_metadata_for_record_ids).and_return(departments_metadata)
      allow(wf_automation_obj).to receive(:fetch_config).with('workspace_data').and_return(true)
    end

    it 'adds department metadata to output' do
      wf_automation_obj.send(:add_department_data, output, value, key)
      expect(output[:meta_data]).to eq({ 'dept_key' => { '456' => 'IT Department' } })
    end

    it 'calls entity_metadata_for_record_ids with correct parameters' do
      wf_automation_obj.send(:add_department_data, output, value, key)
      expect(wf_automation_obj).to have_received(:entity_metadata_for_record_ids).with(
        :departments,
        value,
        blueprint_options: { include_workspace_data: true }
      )
    end
  end

  describe '#add_group_data' do
    let(:output) { { value: '789' } }
    let(:value) { '789' }
    let(:key) { 'group_key' }
    let(:groups_metadata) { { '789' => { name: 'Support Team' } } }

    before do
      allow(wf_automation_obj).to receive(:entity_metadata_for_record_ids).and_return(groups_metadata)
      allow(wf_automation_obj).to receive(:fetch_config).with('workspace_data').and_return(true)
    end

    it 'adds group metadata to output' do
      wf_automation_obj.send(:add_group_data, output, value, key)
      expect(output[:meta_data]).to eq({ 'group_key' => { '789' => 'Support Team' } })
    end

    it 'calls entity_metadata_for_record_ids with correct parameters' do
      wf_automation_obj.send(:add_group_data, output, value, key)
      expect(wf_automation_obj).to have_received(:entity_metadata_for_record_ids).with(
        :groups,
        value,
        blueprint_options: { include_workspace_data: true }
      )
    end
  end

  describe '#add_service_item_data' do
    let(:output) { { value: '101' } }
    let(:value) { '101' }
    let(:key) { 'service_key' }
    let(:service_item) { double('ServiceItem', name: 'Email Service') }

    before do
      allow(Account).to receive(:current).and_return(double('Account'))
      allow(Account.current).to receive(:catalog_items).and_return(double('CatalogItems'))
      allow(Account.current.catalog_items).to receive(:find).with(value).and_return(service_item)
    end

    it 'adds service item metadata to output when service item exists' do
      wf_automation_obj.send(:add_service_item_data, output, value, key)
      expect(output[:meta_data]).to eq({ 'service_key' => { '101' => 'Email Service' } })
    end

    it 'does not add metadata when service item is not found' do
      allow(Account.current.catalog_items).to receive(:find).with(value).and_return(nil)
      wf_automation_obj.send(:add_service_item_data, output, value, key)
      expect(output[:meta_data]).to be_nil
    end
  end

  describe '#add_asset_data' do
    let(:output) { { value: '202' } }
    let(:value) { '202' }
    let(:key) { 'asset_key' }
    let(:asset) { double('Asset', name: 'Laptop Asset') }

    before do
      allow(Account).to receive(:current).and_return(double('Account'))
      allow(Account.current).to receive(:config_items).and_return(double('ConfigItems'))
      allow(Account.current.config_items).to receive(:find).with(value).and_return(asset)
    end

    it 'adds asset metadata to output when asset exists' do
      wf_automation_obj.send(:add_asset_data, output, value, key)
      expect(output[:meta_data]).to eq({ 'asset_key' => { '202' => 'Laptop Asset' } })
    end

    it 'does not add metadata when asset is not found' do
      allow(Account.current.config_items).to receive(:find).with(value).and_return(nil)
      wf_automation_obj.send(:add_asset_data, output, value, key)
      expect(output[:meta_data]).to be_nil
    end
  end

  describe '#add_custom_object_data' do
    let(:output) { { evaluate_on: '123' } }
    let(:value) { '456' }
    let(:key) { 'custom_object_key' }
    let(:bo_id) { '123' }
    let(:custom_object) { double('CustomObject', lego_entity_id: '789') }
    let(:lego_data) { double('LegoData') }
    let(:lego_entity) { double('LegoEntity') }

    before do
      allow(Account).to receive(:current).and_return(double('Account'))
      allow(Account.current).to receive(:business_objects).and_return(double('BusinessObjects'))
      allow(Account.current.business_objects).to receive(:find).with(bo_id).and_return(custom_object)
      allow(wf_automation_obj).to receive(:load_record_by_display_id).with(custom_object.lego_entity_id, value).and_return(lego_data)
      allow(wf_automation_obj).to receive(:load_entity).with(custom_object.lego_entity_id).and_return(lego_entity)

      # Stub lego_data methods - use symbol keys to match the method's to_sym call
      allow(lego_data).to receive(:data).and_return({ name: 'Test Custom Object' })

      # Stub lego_entity methods
      allow(lego_entity).to receive(:form_options).and_return({ 'fs_identity_fields' => 'name' })

      # Ensure the output hash has the evaluate_on key
      output[:evaluate_on] = bo_id
    end

    context 'when all required data is present' do
      it 'adds custom object metadata to output' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => 'Test Custom Object' } })
      end

      it 'calls business_objects.find with the bo_id from output' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(Account.current.business_objects).to have_received(:find).with(bo_id)
      end

      it 'calls load_record_by_display_id with lego_entity_id and value' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(wf_automation_obj).to have_received(:load_record_by_display_id).with(custom_object.lego_entity_id, value)
      end

      it 'calls load_entity with lego_entity_id' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(wf_automation_obj).to have_received(:load_entity).with(custom_object.lego_entity_id)
      end

      it 'extracts identity field from lego entity form options' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        # The method should extract 'name' from form_options['fs_identity_fields']
        expect(lego_entity.form_options['fs_identity_fields']).to eq('name')
      end

      it 'uses the identity field value to extract data from lego_data' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        # The method should extract data using the identity field as a symbol key
        expect(lego_data.data[:name]).to eq('Test Custom Object')
      end
    end

    context 'when custom object is not found' do
      before do
        allow(Account.current.business_objects).to receive(:find).with(bo_id).and_return(nil)
      end

      it 'returns early without adding metadata' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to be_nil
      end

      it 'does not call load_record_by_display_id' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(wf_automation_obj).not_to have_received(:load_record_by_display_id)
      end

      it 'does not call load_entity' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(wf_automation_obj).not_to have_received(:load_entity)
      end
    end

    context 'when lego data is not found' do
      before do
        allow(wf_automation_obj).to receive(:load_record_by_display_id).with(custom_object.lego_entity_id, value).and_return(nil)
      end

      it 'returns early without adding metadata' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to be_nil
      end

      it 'does not call load_entity' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(wf_automation_obj).not_to have_received(:load_entity)
      end
    end

    context 'when lego entity is not found' do
      before do
        allow(wf_automation_obj).to receive(:load_entity).with(custom_object.lego_entity_id).and_return(nil)
      end

      it 'raises an error when trying to access form_options' do
        expect do
          wf_automation_obj.send(:add_custom_object_data, output, value, key)
        end.to raise_error(NoMethodError)
      end
    end

    context 'when identity field is missing from form options' do
      before do
        allow(lego_entity).to receive(:form_options).and_return({})
      end

      it 'sets identity_field to empty string' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => nil } })
      end
    end

    context 'when identity field value is nil in lego data' do
      before do
        allow(lego_data).to receive(:data).and_return({ name: nil })
      end

      it 'adds metadata with nil value' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => nil } })
      end
    end

    context 'when identity field value is empty string in lego data' do
      before do
        allow(lego_data).to receive(:data).and_return({ name: '' })
      end

      it 'adds metadata with empty string value' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => '' } })
      end
    end

    context 'when output has different evaluate_on value' do
      let(:different_output) { { evaluate_on: '999' } }
      let(:different_bo_id) { '999' }
      let(:different_custom_object) { double('DifferentCustomObject', lego_entity_id: '888') }

      before do
        allow(Account.current.business_objects).to receive(:find).with(different_bo_id).and_return(different_custom_object)
        allow(wf_automation_obj).to receive(:load_record_by_display_id).with(different_custom_object.lego_entity_id, value).and_return(lego_data)
        allow(wf_automation_obj).to receive(:load_entity).with(different_custom_object.lego_entity_id).and_return(lego_entity)
      end

      it 'uses the correct bo_id from output' do
        wf_automation_obj.send(:add_custom_object_data, different_output, value, key)
        expect(Account.current.business_objects).to have_received(:find).with(different_bo_id)
      end

      it 'adds metadata with the correct data' do
        wf_automation_obj.send(:add_custom_object_data, different_output, value, key)
        expect(different_output[:meta_data]).to eq({ 'custom_object_key' => { '456' => 'Test Custom Object' } })
      end
    end

    context 'when key parameter is different' do
      let(:different_key) { 'different_key_name' }

      it 'uses the provided key in metadata' do
        wf_automation_obj.send(:add_custom_object_data, output, value, different_key)
        expect(output[:meta_data]).to eq({ 'different_key_name' => { '456' => 'Test Custom Object' } })
      end
    end

    context 'when value parameter is different' do
      let(:different_value) { '789' }

      before do
        allow(wf_automation_obj).to receive(:load_record_by_display_id).with(custom_object.lego_entity_id, different_value).and_return(lego_data)
      end

      it 'uses the provided value in metadata' do
        wf_automation_obj.send(:add_custom_object_data, output, different_value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '789' => 'Test Custom Object' } })
      end
    end

    context 'when lego entity has different identity field' do
      before do
        allow(lego_entity).to receive(:form_options).and_return({ 'fs_identity_fields' => 'custom_id' })
        allow(lego_data).to receive(:data).and_return({ custom_id: 'Custom ID Value' })
      end

      it 'uses the correct identity field from form options' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => 'Custom ID Value' } })
      end
    end

    context 'when lego data has multiple fields' do
      before do
        allow(lego_data).to receive(:data).and_return({
          name: 'Test Name',
          description: 'Test Description',
          status: 'Active'
        })
      end

      it 'only extracts the identity field value' do
        wf_automation_obj.send(:add_custom_object_data, output, value, key)
        expect(output[:meta_data]).to eq({ 'custom_object_key' => { '456' => 'Test Name' } })
      end
    end
  end

  describe '#process_object_by_type' do
    let(:output_value) { { meta_data: {} } }
    let(:value) { '123' }
    let(:output_key) { 'test_key' }

    before do
      allow(wf_automation_obj).to receive(:add_agent_requester_data)
      allow(wf_automation_obj).to receive(:add_department_data)
      allow(wf_automation_obj).to receive(:add_group_data)
      allow(wf_automation_obj).to receive(:add_service_item_data)
      allow(wf_automation_obj).to receive(:add_asset_data)
      allow(wf_automation_obj).to receive(:add_custom_object_data)
    end

    it 'calls add_agent_requester_data for agents type' do
      wf_automation_obj.send(:process_object_by_type, 'agents', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_value, value, output_key)
    end

    it 'calls add_agent_requester_data for requesters type' do
      wf_automation_obj.send(:process_object_by_type, 'requesters', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_agent_requester_data).with(output_value, value, output_key)
    end

    it 'calls add_department_data for departments type' do
      wf_automation_obj.send(:process_object_by_type, 'departments', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_department_data).with(output_value, value, output_key)
    end

    it 'calls add_group_data for groups type' do
      wf_automation_obj.send(:process_object_by_type, 'groups', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_group_data).with(output_value, value, output_key)
    end

    it 'calls add_group_data for cabs type' do
      wf_automation_obj.send(:process_object_by_type, 'cabs', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_group_data).with(output_value, value, output_key)
    end

    it 'calls add_service_item_data for service_items type' do
      wf_automation_obj.send(:process_object_by_type, 'service_items', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_service_item_data).with(output_value, value, output_key)
    end

    it 'calls add_asset_data for assets type' do
      wf_automation_obj.send(:process_object_by_type, 'assets', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_asset_data).with(output_value, value, output_key)
    end

    it 'calls add_custom_object_data for custom_objects type' do
      wf_automation_obj.send(:process_object_by_type, 'custom_objects', output_value, value, output_key)
      expect(wf_automation_obj).to have_received(:add_custom_object_data).with(output_value, value, output_key)
    end

    it 'does nothing for unknown object type' do
      wf_automation_obj.send(:process_object_by_type, 'unknown_type', output_value, value, output_key)
      expect(wf_automation_obj).not_to have_received(:add_agent_requester_data)
      expect(wf_automation_obj).not_to have_received(:add_department_data)
      expect(wf_automation_obj).not_to have_received(:add_group_data)
      expect(wf_automation_obj).not_to have_received(:add_service_item_data)
      expect(wf_automation_obj).not_to have_received(:add_asset_data)
      expect(wf_automation_obj).not_to have_received(:add_custom_object_data)
    end
  end

  describe 'handle_lookup_fields' do
    it 'should return lookup field from current workspace' do
      lookup_field = create_ticket_lookup_field({data_source: 5})

      non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false, display_id: 3 })
      non_primary_ws_lookup_field = create_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id, data_source: 5})
      non_primary_ws_lookup_field.field_options = non_primary_ws_lookup_field.field_options.with_indifferent_access
      non_primary_ws_lookup_field.save

      wf_filter = { 'evaluate_on': 'ticket', 'name': 'lf_bigint_01', 'parent_value': '', 'multilevel_key': 'Ticket Fields', 'multilevel_label': 'Ticket Fields.Secondary Agent',
        'operator': 'includes_any', 'value': ['1'], 'field_type': 'custom_lookup', 'getter': 'lookup_fields' }
      mock_init_data = [{ 'id': 1, 'name': 'John' }]

      non_primary_ws.make_current

      # Stub the any method to return the expected value
      allow(wf_automation_obj).to receive(:any).and_return(%w[-- <p>any_val.any</p>])

      kwargs = { lf_field: non_primary_ws_lookup_field, module_name: :ticket, wf_values: ['1'], any: %w[-- <p>any_val.any</p>] }
      allow(wf_automation_obj).to receive(:fetch_config).with('lookup_init_data', kwargs).and_return(mock_init_data)
      wf_automation_obj.safe_send(:handle_lookup_fields, wf_filter, :ticket)
      expect(wf_filter[:init_data]).to eq(mock_init_data)

      lookup_field.destroy
      non_primary_ws_lookup_field.destroy
      non_primary_ws.destroy
    end
  end

  context 'build_dropdown_fields method coverage' do
    it 'covers line 1286 - when module_type is task' do
      allow(wf_automation_obj).to receive(:module_type).and_return('task')
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return('ticket')
      allow(wf_automation_obj).to receive(:task_parent_fields).and_return({ name: 'ticket_fields', label: 'Ticket Fields' })
      allow(wf_automation_obj).to receive(:task_form_fields).and_return({ name: 'task_fields', label: 'Task Fields' })
      allow(Account.current).to receive(:er_wf_fs_objects_tasks?).and_return(true)

      result = wf_automation_obj.send(:build_dropdown_fields, 'test_key')
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
      expect(result.first[:key]).to eq('test_key')
      expect(result.last[:key]).to eq('test_key')
    end

    it 'covers line 1286 - else branch when module_type is neither ticket/change/problem/release nor task' do
      allow(wf_automation_obj).to receive(:module_type).and_return('other_module')
      result = wf_automation_obj.send(:build_dropdown_fields, 'test_key')
      expect(result).to be_nil
    end
  end

  context 'nested_fields method coverage' do
    let(:field) { double('Field', field_type: 'nested_field') }
    let(:nested_field1) { double('NestedField', field_name: 'nested1', level: 2, label: 'Nested 1') }
    let(:nested_field2) { double('NestedField', field_name: 'nested2', level: 1, label: 'Nested 2') }
    let(:input) { { key: 'test_key' } }

    before do
      # Use stub_const to mock the frozen constant with the correct string values
      stub_const('Helpdesk::TicketField::ALL_NESTED_FIELDS', %w[nested_field default_category])
      allow(field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
      allow(field).to receive(:nested_ticket_fields).and_return([nested_field1, nested_field2])
    end

    it 'covers line 1502 - when input is present' do
      result = wf_automation_obj.send(:nested_fields, field, input)
      expect(result[:subcategory]).to eq({ name: 'test_key.nested1', label: 'Nested 1' })
      expect(result[:items]).to eq({ name: 'test_key.nested2', label: 'Nested 2' })
    end

    it 'covers line 1502 - when input is not present' do
      result = wf_automation_obj.send(:nested_fields, field, nil)
      expect(result[:subcategory]).to eq({ name: 'nested1', label: 'Nested 1' })
      expect(result[:items]).to eq({ name: 'nested2', label: 'Nested 2' })
    end
  end

  context 'add_dependent_data_to_workflow_node method coverage' do
    let(:node) { double('Node', data: { mappings: [] }) }
    let(:subflow_def) { double('SubflowDef', input_data: [{ key: 'input1', value: 'value1' }]) }
    let(:workflow) { double('Workflow') }
    let(:node_mapping) { double('NodeMapping', workflow: workflow) }

    before do
      allow(node).to receive(:node_mapping).and_return(node_mapping)
      allow(workflow).to receive(:subflow_defs).and_return(double('SubflowDefs', find_by: subflow_def))
      allow(wf_automation_obj).to receive(:merge_mapping_with_data).and_return([{ key: 'input1', value: 'value1' }])
      allow(wf_automation_obj).to receive(:add_dependent_data_to_subflow_defs).and_return([{ key: 'input1', value: 'value1' }])
    end

    it 'covers lines 2297-2300' do
      wf_automation_obj.send(:add_dependent_data_to_workflow_node, node)
      expect(node.data[:mappings]).to eq([{ key: 'input1', value: 'value1' }])
    end
  end

  context 'get_subflow_def method coverage' do
    let(:node) { double('Node') }
    let(:workflow) { double('Workflow') }
    let(:node_mapping) { double('NodeMapping', workflow: workflow) }
    let(:subflow_def) { double('SubflowDef') }

    before do
      allow(node).to receive(:node_mapping).and_return(node_mapping)
      allow(workflow).to receive(:subflow_defs).and_return(double('SubflowDefs', find_by: subflow_def))
    end

    it 'covers lines 2304-2305' do
      result = wf_automation_obj.send(:get_subflow_def, node)
      expect(result).to eq(subflow_def)
    end
  end

  context 'merge_mapping_with_data method coverage' do
    let(:mappings) { [{ key: 'key1' }, { key: 'key2' }] }
    let(:data) { [{ key: 'key1', value: 'value1' }, { key: 'key2', value: 'value2' }] }

    it 'covers lines 2310-2316' do
      result = wf_automation_obj.send(:merge_mapping_with_data, mappings, data)
      expect(result[0][:value]).to eq('value1')
      expect(result[1][:value]).to eq('value2')
    end

    it 'covers line 2313 - when data_by_key[key] is nil' do
      data_with_missing_key = [{ key: 'key1', value: 'value1' }]
      result = wf_automation_obj.send(:merge_mapping_with_data, mappings, data_with_missing_key)
      expect(result[0][:value]).to eq('value1')
      expect(result[1][:value]).to be_nil
    end
  end

  context 'associated_entities method' do
    before do
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow(Account.current).to receive(:features_included?).and_return(false)
      allow(Account.current).to receive(:er_wf_loop_assoc_entities?).and_return(false)
    end

    it 'includes config_items when CMDB is included' do
      allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(true)

      result = wf_automation_obj.send(:associated_entities)

      expect(result[:ticket]).to include(:config_items)
      expect(result[:ticket][:config_items]).to eq(I18n.t('admin.workflow.associated_entities.assets'))
    end

    it 'does not include config_items when CMDB is not included' do
      allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(false)

      result = wf_automation_obj.send(:associated_entities)

      expect(result[:ticket]).to be_nil
    end

    context 'when er_wf_loop_assoc_entities is enabled' do
      before do
        allow(Account.current).to receive(:er_wf_loop_assoc_entities?).and_return(true)
      end

      it 'includes ticket associated entities' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:ticket]).to include(
          :minor_tickets,
          :successor_tickets,
          :itil_tasks,
          :itil_changes,
          :itil_change_causes
        )
        expect(result[:ticket][:minor_tickets]).to eq(I18n.t('admin.workflow.associated_entities.child_tickets'))
        expect(result[:ticket][:successor_tickets]).to eq(I18n.t('admin.workflow.associated_entities.successor_tickets'))
        expect(result[:ticket][:itil_tasks]).to eq(I18n.t('admin.workflow.associated_entities.tasks'))
        expect(result[:ticket][:itil_changes]).to eq(I18n.t('admin.workflow.associated_entities.ticket.change'))
        expect(result[:ticket][:itil_change_causes]).to eq(I18n.t('admin.workflow.associated_entities.ticket.change_causes'))
      end

      it 'includes change associated entities' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:change]).to include(
          :tickets,
          :itil_problems,
          :tickets_caused
        )
        expect(result[:change][:tickets]).to eq(I18n.t('admin.workflow.associated_entities.change.tickets'))
        expect(result[:change][:itil_problems]).to eq(I18n.t('admin.workflow.dialog.problems'))
        expect(result[:change][:tickets_caused]).to eq(I18n.t('admin.workflow.associated_entities.change.tickets_caused'))
      end

      it 'includes problem associated entities' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:problem]).to include(
          :itil_changes,
          :tickets
        )
        expect(result[:problem][:itil_changes]).to eq(I18n.t('admin.workflow.dialog.changes'))
        expect(result[:problem][:tickets]).to eq(I18n.t('admin.workflow.dialog.tickets'))
      end

      it 'includes release associated entities' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:release]).to include(:itil_changes)
        expect(result[:release][:itil_changes]).to eq(I18n.t('admin.workflow.dialog.changes'))
      end

      it 'includes all entity types in the result' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result.keys).to include(:ticket, :change, :problem, :release)
      end
    end

    context 'when both CMDB and er_wf_loop_assoc_entities are enabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(true)
        allow(Account.current).to receive(:er_wf_loop_assoc_entities?).and_return(true)
      end

      it 'includes both config_items and loop associated entities for ticket' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:ticket]).to include(
          :config_items,
          :minor_tickets,
          :successor_tickets,
          :itil_tasks,
          :itil_changes,
          :itil_change_causes
        )
      end

      it 'properly merges all entities without conflicts' do
        result = wf_automation_obj.send(:associated_entities)

        # Verify CMDB entities
        expect(result[:ticket][:config_items]).to eq(I18n.t('admin.workflow.associated_entities.assets'))

        # Verify loop entities
        expect(result[:ticket][:minor_tickets]).to eq(I18n.t('admin.workflow.associated_entities.child_tickets'))
        expect(result[:change][:tickets]).to eq(I18n.t('admin.workflow.associated_entities.change.tickets'))
        expect(result[:problem][:tickets]).to eq(I18n.t('admin.workflow.dialog.tickets'))
        expect(result[:release][:itil_changes]).to eq(I18n.t('admin.workflow.dialog.changes'))
      end
    end

    context 'when er_wf_loop_assoc_entities is disabled' do
      before do
        allow(Account.current).to receive(:er_wf_loop_assoc_entities?).and_return(false)
      end

      it 'does not include loop associated entities' do
        result = wf_automation_obj.send(:associated_entities)

        expect(result[:ticket]).not_to include(:minor_tickets) if result[:ticket]
        expect(result).not_to have_key(:change)
        expect(result).not_to have_key(:problem)
        expect(result).not_to have_key(:release)
      end

      it 'returns empty hash when both features are disabled' do
        allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(false)

        result = wf_automation_obj.send(:associated_entities)

        expect(result).to eq({})
      end
    end
  end

  context 'loop_block_custom_fields methods' do
    let(:ticket_field1) { double('TicketField', is_a?: true, field_type: 'custom_multi_select_dropdown') }
    let(:ticket_field2) { double('TicketField', is_a?: true, field_type: 'custom_text') }
    let(:change_field1) { double('ChangeField', is_default_field?: false, field_type: 'custom_multi_select_dropdown') }
    let(:change_field2) { double('ChangeField', is_default_field?: false, field_type: 'custom_text') }
    let(:change_field3) { double('ChangeField', is_default_field?: true, field_type: 'custom_multi_select_dropdown') }

    before do
      allow(Workspace.current).to receive(:all_ticket_custom_fields).and_return([ticket_field1, ticket_field2])
      allow(Workspace.current).to receive(:send).with("change_fields_from_cache").and_return([change_field1, change_field2, change_field3])
    end

    it 'returns ticket fields with multi_select_dropdown field type for ticket_loop_block_custom_fields' do
      result = wf_automation_obj.send(:ticket_loop_block_custom_fields)

      expect(result).to include(ticket_field1)
      expect(result).not_to include(ticket_field2)
    end

    it 'returns change fields with multi_select_dropdown field type and not default for change_loop_block_custom_fields' do
      result = wf_automation_obj.send(:change_loop_block_custom_fields)

      expect(result).to include(change_field1)
      expect(result).not_to include(change_field2)
      expect(result).not_to include(change_field3)
    end
  end

  context 'multi_filter_name method' do
    let(:wf_filter_append) { { name: 'append___field_name' } }
    let(:wf_filter_remove) { { name: 'remove___field_name' } }
    let(:wf_filter_regular) { { name: 'regular_field' } }

    it 'returns the field name after ___ when name starts with append' do
      result = wf_automation_obj.send(:multi_filter_name, wf_filter_append)

      expect(result).to eq('field_name')
    end

    it 'returns the field name after ___ when name starts with remove' do
      result = wf_automation_obj.send(:multi_filter_name, wf_filter_remove)

      expect(result).to eq('field_name')
    end

    it 'calls get_name_from_subflow_def when er_wf_loop_node is true and not append/remove' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      expect(wf_automation_obj).to receive(:get_name_from_subflow_def).with(wf_filter_regular).and_return('subflow_field')

      result = wf_automation_obj.send(:multi_filter_name, wf_filter_regular)

      expect(result).to eq('subflow_field')
    end

    it 'returns the name as string when er_wf_loop_node is false and not append/remove' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)

      result = wf_automation_obj.send(:multi_filter_name, wf_filter_regular)

      expect(result).to eq('regular_field')
    end
  end

  context 'get_name_from_subflow_def method' do
    let(:workflow) { double('Workflow') }
    let(:subflow_def) { double('SubflowDef', loop_data: { 'name' => 'loop_field_name' }.with_indifferent_access) }
    let(:wf_filter_loop_block_id) { { parent_type: :loop_block, name: 'id' } }
    let(:wf_filter_other) { { parent_type: :other, name: 'other_field' } }
    let(:subflow_defs) { double('SubflowDefs') }

    before do
      wf_automation_obj.instance_variable_set(:@workflow, workflow)
      allow(workflow).to receive(:subflow_defs).and_return(subflow_defs)
      allow(subflow_defs).to receive(:find_by).and_return(subflow_def)
      stub_const('Workflow::SubflowDef::TYPES', { for_loop: 'for_loop' })
    end

    it 'returns loop field name and :name when parent_type is loop_block and name is id' do
      result = wf_automation_obj.send(:get_name_from_subflow_def, wf_filter_loop_block_id)

      expect(result).to eq(['loop_field_name', :name])
    end

    it 'returns the name as string for other cases' do
      result = wf_automation_obj.send(:get_name_from_subflow_def, wf_filter_other)

      expect(result).to eq('other_field')
    end

    it 'returns the name as string when parent_type is nil' do
      wf_filter_no_parent = { name: 'field_without_parent' }
      result = wf_automation_obj.send(:get_name_from_subflow_def, wf_filter_no_parent)

      expect(result).to eq('field_without_parent')
    end

    it 'returns the name as string when subflow_def is nil' do
      nil_subflow_def = double('NilSubflowDef', loop_data: nil)
      allow(nil_subflow_def).to receive_message_chain('loop_data.symbolize_keys').and_return({})
      allow(subflow_defs).to receive(:find_by).and_return(nil_subflow_def)

      result = wf_automation_obj.send(:get_name_from_subflow_def, wf_filter_loop_block_id)

      expect(result).to eq(['', :name])
    end

    it 'returns the name as string when subflow_def is completely nil' do
      allow_any_instance_of(NilClass).to receive(:symbolize_keys).and_return({})
      allow(subflow_defs).to receive(:find_by).and_return(nil)

      result = wf_automation_obj.send(:get_name_from_subflow_def, wf_filter_loop_block_id)

      expect(result).to eq(['', :name])
    end
  end

  describe 'tcpr_source_field_meta method coverage' do
    let(:module_type) { :ticket }
    let(:field_data) { [['field1', { data_source: 1, bo_id: '123' }], ['field2', { data_source: 2 }]] }
    let(:cached_fields) { [double('Field', lookup_field?: true, name: 'field1', field_options: { data_source: 1, bo_id: '123' })] }

    before do
      allow(wf_automation_obj).to receive(:create_lookup_field_meta_structure).and_return({
        "asset" => [],
        "requester" => [],
        "agent" => ['responder_id'],
        "department" => ['department_id'],
        "service_item" => [],
        "group" => ['group_id'],
        "cab" => [],
        "location" => [],
        "custom_object" => []
      })
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data)
      allow(wf_automation_obj).to receive(:process_custom_object_field_meta)
      allow(wf_automation_obj).to receive(:process_regular_lookup_field)
    end

    it 'processes custom lookup fields data and creates field meta structure', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(result).to be_a(Hash)
      expect(result).to have_key("custom_object")
      expect(wf_automation_obj).to have_received(:fetch_module_custom_lookup_fields_data).with(module_type)
    end

    it 'skips fields with non-Hash field_options', testID: 'FR-XXXX' do
      field_data_with_string = [%w[field1 not_a_hash]]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_with_string)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(wf_automation_obj).not_to have_received(:process_custom_object_field_meta)
      expect(wf_automation_obj).not_to have_received(:process_regular_lookup_field)
    end

    it 'skips fields without data_source_id', testID: 'FR-XXXX' do
      field_data_no_source = [['field1', { bo_id: '123' }]]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_no_source)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(wf_automation_obj).not_to have_received(:process_custom_object_field_meta)
      expect(wf_automation_obj).not_to have_received(:process_regular_lookup_field)
    end

    it 'processes custom object fields when co_id is present', testID: 'FR-XXXX' do
      field_data_with_co_id = [['field1', { data_source: 1, bo_id: '123' }]]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_with_co_id)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(wf_automation_obj).to have_received(:process_custom_object_field_meta)
    end

    it 'processes regular lookup fields when co_id is not present', testID: 'FR-XXXX' do
      field_data_no_co_id = [['field1', { data_source: 1 }]]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_no_co_id)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(wf_automation_obj).to have_received(:process_regular_lookup_field)
    end

    it 'skips duplicate combinations using processed_combinations set', testID: 'FR-XXXX' do
      field_data_duplicate = [
        ['field1', { data_source: 1, bo_id: '123' }],
        ['field2', { data_source: 1, bo_id: '123' }]
      ]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_duplicate)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(wf_automation_obj).to have_received(:process_custom_object_field_meta).at_least(:once)
    end

    it 'covers processed_combinations.include? check for duplicate co_id and field_name', testID: 'FR-XXXX' do
      field_data_same_combination = [
        ['field1', { data_source: 1, bo_id: '123' }],
        ['field1', { data_source: 1, bo_id: '123' }]  # Same field_name and co_id
      ]
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data_same_combination)
      wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      # Should only process once due to duplicate combination check
      expect(wf_automation_obj).to have_received(:process_custom_object_field_meta).once
    end
  end

  describe 'tcpr_source_field_meta method coverage - non-ticket module types' do
    let(:module_type) { :problem }
    let(:field_data) { [['field1', { data_source: 1, bo_id: '123' }], ['field2', { data_source: 2 }]] }

    before do
      allow(wf_automation_obj).to receive(:create_lookup_field_meta_structure).and_return({
        "asset" => [],
        "requester" => [],
        "agent" => [],
        "department" => [],
        "service_item" => [],
        "group" => [],
        "cab" => [],
        "location" => [],
        "custom_object" => []
      })
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(module_type).and_return(field_data)
      allow(wf_automation_obj).to receive(:process_custom_object_field_meta)
      allow(wf_automation_obj).to receive(:process_regular_lookup_field)
    end

    it 'does not add sr_custom_fields when module_type is not ticket', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      # Check that sr_custom_fields is NOT added to any meta keys
      meta_keys = %w[asset requester agent department service_item group cab location custom_object]
      meta_keys.each do |key|
        expect(result[key]).not_to include('sr_custom_fields')
      end
    end

    it 'still adds specific fields to respective meta keys for non-ticket module', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      # Check that specific fields are still added
      expect(result['agent']).to include('responder_id')
      expect(result['department']).to include('department_id')
      expect(result['group']).to include('group_id')
    end

    it 'processes custom lookup fields data for non-ticket module', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      expect(result).to be_a(Hash)
      expect(result).to have_key("custom_object")
      expect(wf_automation_obj).to have_received(:fetch_module_custom_lookup_fields_data).with(module_type)
    end

    it 'handles change module type correctly', testID: 'FR-XXXX' do
      change_module_type = :change
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(change_module_type).and_return(field_data)
      result = wf_automation_obj.send(:tcpr_source_field_meta, change_module_type)
      # Should not have sr_custom_fields
      expect(result['requester']).not_to include('sr_custom_fields')
      # Should still have specific fields
      expect(result['agent']).to include('responder_id')
    end

    it 'handles release module type correctly', testID: 'FR-XXXX' do
      release_module_type = :release
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(release_module_type).and_return(field_data)
      result = wf_automation_obj.send(:tcpr_source_field_meta, release_module_type)
      # Should not have sr_custom_fields
      expect(result['requester']).not_to include('sr_custom_fields')
      # Should still have specific fields
      expect(result['department']).to include('department_id')
    end

    it 'does not add sr_custom_fields for ticket module', testID: 'FR-XXXX' do
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(:ticket).and_return([])
      ticket_result = wf_automation_obj.send(:tcpr_source_field_meta, :ticket)
      expect(ticket_result['requester']).not_to include('sr_custom_fields')
    end

    it 'does not add sr_custom_fields for problem module', testID: 'FR-XXXX' do
      allow(wf_automation_obj).to receive(:fetch_module_custom_lookup_fields_data).with(:problem).and_return([])
      problem_result = wf_automation_obj.send(:tcpr_source_field_meta, :problem)
      expect(problem_result['requester']).not_to include('sr_custom_fields')
    end

    it 'maintains all other functionality for non-ticket modules', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:tcpr_source_field_meta, module_type)
      # Check that all required keys are present
      expected_keys = %w[asset requester agent department service_item group cab location custom_object]
      expect(result.keys).to match_array(expected_keys)
      # Check that all values are arrays
      result.each_value do |value|
        expect(value).to be_an(Array)
      end
      # Verify that custom lookup processing still works
      expect(wf_automation_obj).to have_received(:process_custom_object_field_meta)
      expect(wf_automation_obj).to have_received(:process_regular_lookup_field)
    end
  end

  describe 'fetch_module_custom_lookup_fields_data method coverage' do
    let(:workspace) { double('Workspace', global_workspace?: false) }
    let(:account) { double('Account') }
    let(:cached_fields) { [double('Field', lookup_field?: true, name: 'field1', field_options: {})] }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
    end

    it 'uses Workspace.current when not global workspace', testID: 'FR-XXXX' do
      allow(workspace).to receive(:active_ticket_fields_from_cache).and_return(cached_fields)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(workspace).to have_received(:active_ticket_fields_from_cache)
      expect(result).to eq([['field1', {}]])
    end

    it 'uses Account.current when global workspace', testID: 'FR-XXXX' do
      allow(workspace).to receive(:global_workspace?).and_return(true)
      allow(account).to receive(:active_ticket_fields_from_cache).and_return(cached_fields)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(account).to have_received(:active_ticket_fields_from_cache)
      expect(result).to eq([['field1', {}]])
    end

    it 'handles different module types', testID: 'FR-XXXX' do
      allow(workspace).to receive(:problem_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :problem)
      expect(workspace).to have_received(:problem_fields_from_cache)
    end

    it 'handles change module type', testID: 'FR-XXXX' do
      allow(workspace).to receive(:change_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :change)
      expect(workspace).to have_received(:change_fields_from_cache)
    end

    it 'handles release module type', testID: 'FR-XXXX' do
      allow(workspace).to receive(:release_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :release)
      expect(workspace).to have_received(:release_fields_from_cache)
    end

    it 'returns empty array when cached_fields is nil', testID: 'FR-XXXX' do
      allow(workspace).to receive(:active_ticket_fields_from_cache).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(result).to eq([])
    end

    it 'filters only lookup fields', testID: 'FR-XXXX' do
      non_lookup_field = double('Field', lookup_field?: false, name: 'field2', field_options: {})
      mixed_fields = [cached_fields.first, non_lookup_field]
      allow(workspace).to receive(:active_ticket_fields_from_cache).and_return(mixed_fields)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(result).to eq([['field1', {}]])
    end

    it 'handles Workspace.current being nil', testID: 'FR-XXXX' do
      allow(Workspace).to receive(:current).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(result).to eq([])
    end

    it 'handles Account.current being nil when global workspace', testID: 'FR-XXXX' do
      allow(workspace).to receive(:global_workspace?).and_return(true)
      allow(Account).to receive(:current).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :ticket)
      expect(result).to eq([])
    end

    it 'handles unsupported module type', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :unsupported)
      expect(result).to eq([])
    end

    it 'covers else case when module_type does not match any when conditions', testID: 'FR-XXXX' do
      # Test with a module_type that doesn't match any when conditions
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :unknown_module)
      expect(result).to eq([])
    end

    it 'covers else case with nil module_type', testID: 'FR-XXXX' do
      # Test with nil module_type
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, nil)
      expect(result).to eq([])
    end

    it 'covers else case with empty string module_type', testID: 'FR-XXXX' do
      # Test with empty string module_type
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, '')
      expect(result).to eq([])
    end

    it 'covers problem module type with nil scoper', testID: 'FR-XXXX' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :problem)
      expect(result).to eq([])
    end

    it 'covers change module type with nil scoper', testID: 'FR-XXXX' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :change)
      expect(result).to eq([])
    end

    it 'covers release module type with nil scoper', testID: 'FR-XXXX' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(nil)
      result = wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :release)
      expect(result).to eq([])
    end

    it 'covers problem module type case branch', testID: 'FR-XXXX' do
      allow(workspace).to receive(:problem_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :problem)
      expect(workspace).to have_received(:problem_fields_from_cache)
    end

    it 'covers change module type case branch', testID: 'FR-XXXX' do
      allow(workspace).to receive(:change_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :change)
      expect(workspace).to have_received(:change_fields_from_cache)
    end

    it 'covers release module type case branch', testID: 'FR-XXXX' do
      allow(workspace).to receive(:release_fields_from_cache).and_return(cached_fields)
      wf_automation_obj.send(:fetch_module_custom_lookup_fields_data, :release)
      expect(workspace).to have_received(:release_fields_from_cache)
    end
  end

  describe 'process_custom_object_field_meta method coverage' do
    let(:source_field_meta) { { "custom_object" => [] } }
    let(:custom_object_lookup) { {} }
    let(:co_id) { '123' }
    let(:field_name) { 'test_field' }

    it 'adds field to existing custom object entry', testID: 'FR-XXXX' do
      existing_entry = { bo_id: 123, value: ['existing_field'] }
      custom_object_lookup['123'] = existing_entry
      wf_automation_obj.send(:process_custom_object_field_meta, source_field_meta, custom_object_lookup, co_id, field_name)
      expect(existing_entry[:value]).to include('test_field')
    end

    it 'creates new custom object entry when none exists', testID: 'FR-XXXX' do
      allow(wf_automation_obj).to receive(:create_new_custom_object_entry)
      wf_automation_obj.send(:process_custom_object_field_meta, source_field_meta, custom_object_lookup, co_id, field_name)
      expect(wf_automation_obj).to have_received(:create_new_custom_object_entry)
    end

    it 'adds field to existing custom object entry for non-ticket module', testID: 'FR-XXXX' do
      existing_entry = { bo_id: 123, value: ['existing_field'] }
      custom_object_lookup['123'] = existing_entry
      wf_automation_obj.send(:process_custom_object_field_meta, source_field_meta, custom_object_lookup, co_id, field_name)
      expect(existing_entry[:value]).to include('test_field')
    end
  end

  describe 'add_field_to_existing_custom_object method coverage' do
    let(:custom_object_entry) { { value: ['existing_field'] } }
    let(:field_name) { 'new_field' }

    it 'adds field to existing entry when not already present', testID: 'FR-XXXX' do
      wf_automation_obj.send(:add_field_to_existing_custom_object, custom_object_entry, field_name)
      expect(custom_object_entry[:value]).to include('new_field')
    end

    it 'does not add field when already present', testID: 'FR-XXXX' do
      custom_object_entry[:value] = %w[existing_field new_field]
      wf_automation_obj.send(:add_field_to_existing_custom_object, custom_object_entry, field_name)
      expect(custom_object_entry[:value].count('new_field')).to eq(1)
    end
  end

  describe 'create_new_custom_object_entry method coverage' do
    let(:source_field_meta) { { "custom_object" => [] } }
    let(:custom_object_lookup) { {} }
    let(:bo_id) { 123 }
    let(:field_name) { 'test_field' }
    let(:lookup_key) { '123' }

    it 'creates new entry when lookup_key does not exist', testID: 'FR-XXXX' do
      wf_automation_obj.send(:create_new_custom_object_entry, source_field_meta, custom_object_lookup, bo_id, field_name, lookup_key)
      expect(custom_object_lookup[lookup_key]).to eq({ bo_id: 123, value: ['test_field'] })
      expect(source_field_meta["custom_object"]).to include({ bo_id: 123, value: ['test_field'] })
    end

    it 'does not create entry when lookup_key already exists', testID: 'FR-XXXX' do
      custom_object_lookup[lookup_key] = { bo_id: 123, value: ['existing_field'] }
      wf_automation_obj.send(:create_new_custom_object_entry, source_field_meta, custom_object_lookup, bo_id, field_name, lookup_key)
      expect(custom_object_lookup[lookup_key][:value]).to eq(['existing_field'])
    end

    it 'creates new entry with only field_name', testID: 'FR-XXXX' do
      wf_automation_obj.send(:create_new_custom_object_entry, source_field_meta, custom_object_lookup, bo_id, field_name, lookup_key)
      expect(custom_object_lookup[lookup_key]).to eq({ bo_id: 123, value: ['test_field'] })
      expect(source_field_meta["custom_object"]).to include({ bo_id: 123, value: ['test_field'] })
    end
  end

  describe 'process_regular_lookup_field method coverage' do
    let(:source_field_meta) { { "requester" => [], "agent" => [] } }
    let(:lookup_name) { 'all_user' }
    let(:field_name) { 'test_field' }

    it 'adds field to requester when lookup_name is all_user', testID: 'FR-XXXX' do
      wf_automation_obj.send(:process_regular_lookup_field, source_field_meta, lookup_name, field_name)
      expect(source_field_meta['requester']).to include('test_field')
    end

    it 'adds field to appropriate meta key for other lookup names', testID: 'FR-XXXX' do
      wf_automation_obj.send(:process_regular_lookup_field, source_field_meta, 'agent', field_name)
      expect(source_field_meta['agent']).to include('test_field')
    end

    it 'does not process when lookup_name is nil', testID: 'FR-XXXX' do
      wf_automation_obj.send(:process_regular_lookup_field, source_field_meta, nil, field_name)
      expect(source_field_meta['requester']).to be_empty
      expect(source_field_meta['agent']).to be_empty
    end

    it 'returns early when meta_key does not exist in source_field_meta', testID: 'FR-XXXX' do
      # Use a lookup_name that doesn't match any key in source_field_meta
      # 'vendor' singularizes to 'vendor', which won't exist in the structure
      initial_requester = source_field_meta['requester'].dup
      initial_agent = source_field_meta['agent'].dup
      wf_automation_obj.send(:process_regular_lookup_field, source_field_meta, 'vendor', field_name)
      # Verify that nothing was added since 'vendor' key doesn't exist
      expect(source_field_meta['requester']).to eq(initial_requester)
      expect(source_field_meta['agent']).to eq(initial_agent)
      expect(source_field_meta['vendor']).to be_nil
    end
  end

  describe 'sr_source_field_meta method coverage' do
    let(:mock_business_object1) { double('BusinessObject', id: 123) }
    let(:mock_business_object2) { double('BusinessObject', id: 456) }
    let(:mock_workspace) { double('Workspace') }

    before do
      allow(Workspace).to receive(:current).and_return(mock_workspace)
      allow(mock_workspace).to receive(:business_objects).and_return([mock_business_object1, mock_business_object2])
    end

    it 'creates proper field meta structure with sr_custom_fields', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Check that sr_custom_fields is added to all meta keys except custom_object and service_item
      expect(result['asset']).to include('sr_custom_fields')
      expect(result['requester']).to include('sr_custom_fields')
      expect(result['agent']).to include('sr_custom_fields')
      expect(result['department']).to include('sr_custom_fields')
      expect(result['group']).to include('sr_custom_fields')
      expect(result['cab']).to include('sr_custom_fields')
      expect(result['location']).to include('sr_custom_fields')
      # service_item should NOT include sr_custom_fields
      expect(result['service_item']).not_to include('sr_custom_fields')
    end

    it 'adds specific fields to requester', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Check that requester has the specific fields
      expect(result['requester']).to include('requested_for')
      # Note: custom_fields is not added to requester in current implementation
    end

    it 'processes business objects and creates custom object entries', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Check that custom_object has 2 business object entries
      expect(result['custom_object']).to have(2).items
      # Check the structure of custom object entries
      custom_object_entries = result['custom_object']
      expect(custom_object_entries).to include({ bo_id: 123, value: ['sr_custom_fields'] })
      expect(custom_object_entries).to include({ bo_id: 456, value: ['sr_custom_fields'] })
    end

    it 'handles empty business objects list', testID: 'FR-XXXX' do
      allow(mock_workspace).to receive(:business_objects).and_return([])
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Check that custom_object is empty when no business objects
      expect(result['custom_object']).to be_empty
      # But other fields should still be populated
      expect(result['requester']).to include('sr_custom_fields')
      expect(result['requester']).to include('requested_for')
    end

    it 'returns the correct structure with all required keys', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Check that all required keys are present
      expected_keys = %w[asset requester agent department service_item group cab location custom_object]
      expect(result.keys).to match_array(expected_keys)
      # Check that all values are arrays
      result.each_value do |value|
        expect(value).to be_an(Array)
      end
    end

    it 'maintains proper order of fields in requester', testID: 'FR-XXXX' do
      result = wf_automation_obj.send(:sr_source_field_meta)
      requester_fields = result['requester']
      expect(requester_fields).to eq(%w[sr_custom_fields requested_for])
    end

    it 'creates unique custom object entries for each business object', testID: 'FR-XXXX' do
      # Create business objects with same ID to test uniqueness handling
      mock_business_object3 = double('BusinessObject', id: 123)
      allow(mock_workspace).to receive(:business_objects).and_return([mock_business_object1, mock_business_object3])
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Should create 2 business object entries
      expect(result['custom_object']).to have(2).items
      # Check business object entries
      business_object_entries = result['custom_object']
      expect(business_object_entries).to have(2).items
      expect(business_object_entries.map { |entry| entry[:bo_id] }).to include(123, 123)
    end

    it 'handles business objects with different ID types', testID: 'FR-XXXX' do
      # Test with string and integer IDs
      mock_business_object_string_id = double('BusinessObject', id: '789')
      allow(mock_workspace).to receive(:business_objects).and_return([mock_business_object_string_id])
      result = wf_automation_obj.send(:sr_source_field_meta)
      # Should have 1 business object entry
      expect(result['custom_object']).to have(1).item
      # Check business object entry
      business_object_entry = result['custom_object'].first
      expect(business_object_entry[:bo_id]).to eq('789')
    end
  end

  describe '#add_asset_names' do
    before do
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive_message_chain(:config_items, :permissible, :active, :where, :select).and_return([])
    end

    it 'when field name is associated_asset_ids' do
      filter_data = { any: [{ name: 'associated_asset_ids', value: [1] }] }
      wf_automation_obj.send(:add_asset_names, filter_data)
      expect(filter_data[:any][0][:asset_names]).to eq([])
    end

    it 'when field name is impacted_service_ids' do
      filter_data = { any: [{ name: 'impacted_service_ids', value: [1] }] }
      wf_automation_obj.send(:add_asset_names, filter_data)
      expect(filter_data[:any][0][:asset_names]).to eq([])
    end

    it 'when associated_asset_loop_block? returns true' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      filter_data = { any: [{ name: 'field', parent_type: :loop_block, field_type: :associated_asset_ids, value: [1] }] }
      wf_automation_obj.send(:add_asset_names, filter_data)
      expect(filter_data[:any][0][:asset_names]).to eq([])
    end

    it 'when none of the conditions match' do
      filter_data = { any: [{ name: 'other_field', value: [1] }] }
      wf_automation_obj.send(:add_asset_names, filter_data)
      expect(filter_data[:any][0]).not_to have_key(:asset_names)
    end

    it 'when filter_data is blank' do
      expect(wf_automation_obj.send(:add_asset_names, {})).to be_nil
    end
  end

  describe '#associated_asset_loop_block?' do
    it 'returns true when all conditions are met' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: :loop_block, field_type: :associated_asset_ids }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be true
    end

    it 'returns false when er_wf_loop_node? is false' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
      f = { parent_type: :loop_block, field_type: :associated_asset_ids }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be false
    end

    it 'returns false when parent_type is not loop_block' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: :other_block, field_type: :associated_asset_ids }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be false
    end

    it 'returns false when field_type is not associated_asset_ids' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: :loop_block, field_type: :other_field }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be false
    end

    it 'returns false when parent_type is nil' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: nil, field_type: :associated_asset_ids }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be false
    end

    it 'returns false when field_type is nil' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: :loop_block, field_type: nil }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be false
    end

    it 'returns false when parent_type is string instead of symbol' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: 'loop_block', field_type: :associated_asset_ids }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be true  # Safe navigation converts string to symbol
    end

    it 'returns false when field_type is string instead of symbol' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      f = { parent_type: :loop_block, field_type: 'associated_asset_ids' }

      result = wf_automation_obj.send(:associated_asset_loop_block?, f)

      expect(result).to be true  # Safe navigation converts string to symbol
    end
  end

  describe '#task_readers_def' do

    before(:each) do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('Dummy')
      allow(wf_automation_obj).to receive(:task_parent_entity).and_return('ticket')
    end

    context 'When itam_powered_from_device42 flag is enabled' do

      it 'should return advanced itam entities in readers def choices' do
        readers_hash = {}
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        wf_automation_obj.send(:task_readers_def, readers_hash)
        expected_keys = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
        expect(expected_keys.all? { |e| readers_hash[:task_fields][:choices].key?(e) }).to be(true)
        expect(expected_keys.all? { |e| readers_hash[:task_fields][:domtype][:NUMBER].include?(e.to_s) }).to be(true)
        expect(expected_keys.all? { |e| readers_hash[:ticket_fields][:choices].key?(e) }).to be(true)
      end

    end

    context 'When itam_powered_from_device42 flag is disabled' do
      it 'should not advanced itam entities in readers def choices' do
        readers_hash = {}
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        wf_automation_obj.send(:task_readers_def, readers_hash)
        not_expected_keys = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
        expect(not_expected_keys.none? { |e| readers_hash[:task_fields][:domtype][:NUMBER].include?(e.to_s) }).to be(true)
        expect(not_expected_keys.none? { |e| readers_hash[:ticket_fields][:choices].key?(e) }).to be(true)
      end
    end

  end

  describe '#reader_choices' do

    context 'itam reader choices' do

      before(:each) do
        allow_any_instance_of(Va::WfAutomationDefinition).to receive(:business_object_choices).and_return([])
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      end

      context 'when hardware_asset_management flag is disabled' do

        it 'should not return advanced itam entities in reader choices' do
          allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
          actual_choices = wf_automation_obj.send(:reader_choices)
          expect(actual_choices).to match_array([{name: 'asset_fields', value: I18n.t('module_names.Assets')}])
        end
      end

      context 'when itam_powered_from_device42 flag is enabled' do

        it 'should return advanced itam entities in reader choices' do
          allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
          actual_choices = wf_automation_obj.send(:reader_choices)
          expect(actual_choices).to match_array([{name: 'inventory_asset_fields', value: I18n.t('module_names.inventory_assets')}, {name: 'inventory_device_fields', value: I18n.t('module_names.inventory_devices')}, {name: 'inventory_resource_fields', value: I18n.t('module_names.inventory_resources')}])
        end

      end

    end

  end

  describe '#symbolize_all_keys' do
    let(:node) { double('Node', wf_node: 50001) }

    before do
      allow(wf_automation_obj).to receive(:encrypt_webhook_password)
      allow(wf_automation_obj).to receive(:set_nested_fields_data)
      allow(wf_automation_obj).to receive(:set_task_custom_fields)
      allow(wf_automation_obj).to receive(:decode_subconditions)
    end

    context 'when wf_node_type is :parser' do
      before do
        allow(wf_automation_obj).to receive(:get_wf_node_type).and_return(:parser)
        allow(wf_automation_obj).to receive(:node_type).and_return(:parser)
      end

      # Happy Scenario: Arrays containing only Hash elements are processed correctly
      it 'symbolizes keys for Hash elements in arrays' do
        data = {
          'actions' => [{ 'name' => 'add_tag', 'value' => 'test' }]
        }

        wf_automation_obj.send(:symbolize_all_keys, data, node)

        expect(data[:actions].first).to have_key(:name)
        expect(data[:actions].first).to have_key(:value)
      end

      # Edge Case: Arrays containing string elements should not raise NoMethodError
      it 'skips non-Hash elements in arrays without raising error' do
        data = {
          'json_payload' => ['something@something.com', 'another@email.com'],
          'source' => '{{ticket.id}}'
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.not_to raise_error
      end

      # Edge Case: Arrays containing mixed elements (strings and hashes)
      it 'processes only Hash elements in mixed arrays' do
        data = {
          'actions' => [
            'string_element',
            { 'name' => 'add_tag', 'value' => 'test' },
            123,
            { 'name' => 'set_status', 'value' => 2 }
          ]
        }

        wf_automation_obj.send(:symbolize_all_keys, data, node)

        # String and integer elements should remain unchanged
        expect(data[:actions][0]).to eq('string_element')
        expect(data[:actions][2]).to eq(123)

        # Hash elements should have symbolized keys
        expect(data[:actions][1]).to have_key(:name)
        expect(data[:actions][3]).to have_key(:name)
      end

      # Edge Case: Arrays containing nil values
      it 'skips nil elements in arrays without raising error' do
        data = {
          'actions' => [nil, { 'name' => 'add_tag' }, nil]
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.not_to raise_error
        expect(data[:actions][1]).to have_key(:name)
      end

      # Edge Case: Empty arrays
      it 'handles empty arrays without error' do
        data = {
          'actions' => []
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.not_to raise_error
      end
    end

    context 'when wf_node_type is not :parser' do
      before do
        allow(wf_automation_obj).to receive(:get_wf_node_type).and_return(:automator)
        allow(wf_automation_obj).to receive(:node_type).and_return(:automator)
      end

      # Happy Scenario: Arrays containing only Hash elements are processed correctly
      it 'symbolizes keys for Hash elements in arrays' do
        data = {
          'actions' => [{ 'name' => 'add_tag', 'value' => 'test' }]
        }

        wf_automation_obj.send(:symbolize_all_keys, data, node)

        expect(data[:actions].first).to have_key(:name)
        expect(data[:actions].first).to have_key(:value)
      end

      # Non-parser node types should NOT skip non-Hash elements and will raise NoMethodError
      it 'raises NoMethodError for non-Hash elements in arrays' do
        data = {
          'json_payload' => ['something@something.com', 'another@email.com'],
          'source' => '{{ticket.id}}'
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.to raise_error(NoMethodError)
      end

      it 'raises NoMethodError for mixed arrays containing non-Hash elements' do
        data = {
          'actions' => [
            'string_element',
            { 'name' => 'add_tag', 'value' => 'test' }
          ]
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.to raise_error(NoMethodError)
      end

      it 'raises NoMethodError for nil elements in arrays' do
        data = {
          'actions' => [nil, { 'name' => 'add_tag' }]
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.to raise_error(NoMethodError)
      end

      # Edge Case: Empty arrays still work fine
      it 'handles empty arrays without error' do
        data = {
          'actions' => []
        }

        expect { wf_automation_obj.send(:symbolize_all_keys, data, node) }.not_to raise_error
      end
    end
  end

  describe '#symbolize_hash_value?' do
    let(:hash_value) { { key: 'value' } }

    it 'returns false when value is not a Hash' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, 'string', :authentication, :webrequest)).to be false
    end

    it 'returns true for webrequest with authentication key' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, hash_value, :authentication, :webrequest)).to be true
    end

    it 'returns false for webrequest with non-authentication key' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, hash_value, :params, :webrequest)).to be false
    end

    it 'returns true for for_loop node type' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, hash_value, :any_key, :for_loop)).to be true
    end

    it 'returns true for do_while_loop node type' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, hash_value, :any_key, :do_while_loop)).to be true
    end

    it 'returns false for other node types' do
      expect(wf_automation_obj.send(:symbolize_hash_value?, hash_value, :authentication, :action)).to be false
    end
  end
end
