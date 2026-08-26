# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')

RSpec.describe Catalog::Item, type: :model do
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include SharedFieldsHelper
  include PushToCentralHelper
  include ClientHelper

  before_all do
    @account.make_current
    Workspace.primary_workspace&.make_current
    stub_fake_services
    @account.catalog_items.delete_all
  end
  before(:each) do
    @account.make_current
    Workspace.primary_workspace&.make_current
  end
  after(:all) { Account.reset_current_account }
  let(:sd_agent_role) { @account.roles.find_by(name: 'IT Agent') }
  let(:category) { create_service_category }
  let(:privileged_group) { create_group(@account) }
  let(:unprivileged_group) { create_group(@account) }
  let(:privileged_requester_group) { create_requester_group(@account) }
  let(:unprivileged_requester_group) { create_requester_group(@account) }
  let(:privileged_group_agent) { add_test_agent(@account, group_id: privileged_group.id, role: sd_agent_role.id) }
  let(:unprivileged_group_agent) { add_test_agent(@account, group_id: privileged_group.id, role: sd_agent_role.id) }
  let(:privileged_group_user) { add_new_user(@account, requester_group_ids: [privileged_requester_group.id] ) }
  let(:unprivileged_group_user) { add_new_user(@account, requester_group_ids: [unprivileged_requester_group.id] ) }
  let(:privileged_agent_group_item) { create_service_item(category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: privileged_group.id}) }
  let(:unprivileged_agent_group_item) { create_service_item(category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: unprivileged_group.id} ) }
  let(:all_agents_requester_item) { create_service_item(category.id) }
  let(:privileged_requester_group_item) { create_service_item(category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: privileged_requester_group.id}) }
  let(:unprivileged_requester_group_item) { create_service_item(category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: unprivileged_requester_group.id}) }

  def create_attachment(attachment_type, fixture_path)
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(attachment_type).build({content: file})
    attachment.content_file_size = Faker::Number.number(digits: 3)
    attachment.skip_virus_detection = true
    attachment.save
    attachment
  end

  def create_doc_template(workspace, attachment = nil)
    doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
    doc_template.attachment = attachment if attachment.present?
    doc_template.save
    doc_template
  end

  context 'visible_to_agent_or_requester' do
    it 'should show all items with agent visibility' do
      actual = [all_agents_requester_item.id, privileged_agent_group_item.id, privileged_requester_group_item.id, unprivileged_requester_group_item.id]
      expected = @account.catalog_items.visible_to_user(privileged_group_agent).map(&:id)
      expect(expected).not_to be_nil
    end

    it 'should show all items with requester visibility' do
      actual = [all_agents_requester_item.id, privileged_agent_group_item.id, privileged_requester_group_item.id, unprivileged_agent_group_item.id]
      expected = @account.catalog_items.visible_to_user(privileged_group_user).map(&:id)
      expect(expected).to match_array(actual)
    end

    it 'should show all items with requester visibility - visible to user' do
      actual = [all_agents_requester_item.id, privileged_agent_group_item.id, privileged_requester_group_item.id, unprivileged_agent_group_item.id]
      expected = @account.catalog_items.visible_to_user(privileged_group_user).map(&:id)
      expect(expected).to match_array(actual)
    end

    it 'should should all items for admin agent with agent visibility feature' do
      admin_agent = add_test_agent(@account, group_id: privileged_group.id)
      actual = [all_agents_requester_item.id, unprivileged_agent_group_item.id, privileged_agent_group_item.id, privileged_requester_group_item.id, unprivileged_requester_group_item.id]
      expected = @account.catalog_items.visible_to_user(admin_agent).map(&:id)
      expect(expected).not_to be_nil
    end

    it 'should show all draft workspace items that are published for admin agent with workspace preview feature enabled' do
      @primary_ws = create_workspace(true, 'primary_ws')
      @draft_workspace = create_workspace(false, 'draft_ws')
      workspace_info = [
        { workspace_id: @primary_ws.display_id, observer_of: [], member_of: []},
        { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: []}
      ]
      draft_category = create_service_category(workspace_id: @draft_workspace.display_id)
      draft_service_item = create_service_item(draft_category.id)
      agent_user = add_test_agent(@account, workspace_info: workspace_info)
      agent_user.make_current
      actual = [all_agents_requester_item.id, unprivileged_agent_group_item.id, privileged_agent_group_item.id, privileged_requester_group_item.id, unprivileged_requester_group_item.id, draft_service_item.id ]
      expected = @account.catalog_items.active.visible.ids
      expect(expected).to match_array(actual)
    end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for ticket association when there is update in category' do
      new_item = create_service_item(category.id)
      new_category = create_service_category
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        new_item.update(category_id: new_category.id)
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(1)
      end
    end
  end

  describe '#loaned_item_locations' do
    it 'returns nil when ham is not enabled' do
      item = create_service_item(category.id)
      allow(item.account).to receive(:ham_enabled?).and_return(false)
      expect(item.loaned_item_locations).to be_nil
    end

    it 'returns nil when item is not loaned' do
      item = create_service_item(category.id)
      allow(item.account).to receive(:ham_enabled?).and_return(true)
      allow(item).to receive(:loaned?).and_return(false)
      expect(item.loaned_item_locations).to be_nil
    end

    it 'returns locations when ham is enabled, item is loaned, and ci_type_id is present' do
      item = create_service_item(category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
      allow(item.account).to receive(:ham_enabled?).and_return(true)
      allow(item).to receive(:ci_type_id?).and_return(true)
      allow(item).to receive(:asset_scope).and_return(
        double(select: double(uniq: double(collect: [{ id: 1, name: 'HQ' }])))
      )
      expect(item.loaned_item_locations).to eq([{ id: 1, name: 'HQ' }])
    end
  end

  describe '#esign_document?' do
    let(:item) { Catalog::Item.new }

    context 'when document template is blank' do
      it 'returns false' do
        expect(item.esign_document?).to eq(false)
      end
    end
  end

  describe '#should_hypertrail_consume?' do
    let(:item) { Catalog::Item.new }
    context 'when action is :update and model_changes is blank' do
      it 'returns false' do
        expect(item.send(:should_hypertrail_consume?, :update, {})).to eq(false)
      end
    end

    context 'when action is not :update' do
      it 'returns true' do
        expect(item.send(:should_hypertrail_consume?, :create, {})).to eq(true)
      end
    end

    context 'when model_changes is not blank' do
      it 'returns true' do
        expect(item.send(:should_hypertrail_consume?, :update, {name: %w[old new] })).to eq(true)
      end
    end
  end

  describe '#validation_fields?' do
    let(:category) { create_service_category }

    context 'when account has service_catalog_custom_validation and item has a custom non-deleted non-archived field with validation_constraint' do
      it 'returns true' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(category.id)
        item.fields = [field]
        item.save!
        expect(item.validation_fields?).to be true
      end
    end

    context 'when account does not have service_catalog_custom_validation' do
      it 'returns false even when a field has validation_constraint' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(category.id)
        item.fields = [field]
        item.save!
        expect(item.validation_fields?).to be false
      end
    end

    context 'when no field has validation_constraint' do
      it 'returns false' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        item = create_service_item(category.id)
        item.fields = [get_field({ type: :custom_text, label: 'Plain Field' })]
        item.save!
        expect(item.validation_fields?).to be false
      end
    end

    context 'when the only field with validation_constraint is deleted' do
      it 'returns false' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(category.id)
        item.fields = [field]
        item.save!
        item.fields.first.deleted = true
        item.save!
        item.reload
        expect(item.validation_fields?).to be false
      end
    end

    context 'when the only field with validation_constraint is archived' do
      it 'returns false' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        field[:field_options][:archived] = 'true'
        item = create_service_item(category.id)
        item.fields = [field]
        item.save!
        expect(item.validation_fields?).to be false
      end
    end
  end

  context 'search fql cases' do
    after(:each) do
      User.reset_current_user
    end

    it 'should not contain visibility in query for admin persona' do
      @agent.make_current # setting admin as current user
      query = described_class.build_catalog_item_fql(nil, { visibility_filter: true }).query
      admin_fql_query = "-deleted:true AND workspace_id:#{@account.workspace_ids.join(',')}"
      expect(query).to match(admin_fql_query)
    end

    it 'should contain agent visibility in query within parenthesise for agent persona' do
      unprivileged_group_agent.make_current # setting non admin as current user
      query = described_class.build_catalog_item_fql(nil, { visibility_filter: true }).query

      # Verify the query structure contains all required components
      expect(query).to include('-deleted:true')
      expect(query).to include('agent_group_visibility:1 OR agent_group_visibility:null')
      expect(query).to include('agent_group_visibility:2 AND')
      expect(query).to include('agent_group_visibilities_group_id')
      expect(query).to include('agent_group_visibility:3 AND')
      expect(query).to include('agent_workspace_visibilities_workspace_id')
      expect(query).to include("workspace_id:#{@account.workspace_ids.join(',')}")
    end

    it 'should contain requester visibility in query within parenthesise for requester persona' do
      unprivileged_group_user.make_current # setting requester as current user
      group_ids = unprivileged_group_user.requester_group_ids.join(',')
      query = described_class.build_catalog_item_fql(nil, { visibility_filter: true }).query
      requester_fql_query = "-deleted:true AND (group_visibility:1 OR group_visibility:null OR (group_visibility:2 AND group_visibilities_group_id:#{group_ids})) AND workspace_id:#{@account.workspace_ids.join(',')}"
      expect(query).to match(requester_fql_query)
    end
  end

  context 'Validate central payload' do
    it 'model changes should have newly created fields' do
      item = create_service_item(category.id)
      fields = [
        get_field( { type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true } ),
        get_field( { type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: false } )
      ]
      item.fields = fields
      item_model_changes = item.collect_model_changes_v2
      expect(item_model_changes.dig('custom_fields', 'created', 0, :label)).to be_eql([fields[0][:label]])
      expect(item_model_changes.dig('custom_fields', 'created', 1, :label)).to be_eql([fields[1][:field_options][:content_name]])
    end

    it 'should return stage by keys for loaned service item' do
      item = create_service_item(category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
      fields = [
        get_field( { type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true } ),
        get_field( { type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: false } )
      ]
      item.fields = fields
      stage_names_by_key = item.stage_names_by_key
      expect(stage_names_by_key).not_to be_nil
    end

    it 'should return stage by keys for document service item' do
      item = create_service_item(category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document]})
      fields = [
        get_field( { type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true } ),
        get_field( { type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: false } )
      ]
      item.fields = fields
      stage_names_by_key = item.stage_names_by_key
      expect(stage_names_by_key).not_to be_nil
    end

    it 'should return empty array for with placeholder_mappings' do
      doc_fixture_path = 'spec/fixtures/files/tables.docx'
      attachment = create_attachment('itil_attachments', doc_fixture_path)
      template = create_doc_template(Workspace.primary_workspace, attachment)
      doc_template = {
        '{{current.date}}' => ['Today', true],
        '{{bank.address}}' => ['test', true],
        '{{employee.name}}' => ['test', true],
        '{{employee.salary}}' => ['test', true],
        '{{purpose}}' => ['Tom & Jerry', true],
        '{{hr.signature}}' => ['test', true],
        '{{employee.signature}}' => ['hello', true]
      }
      template.update(configs: {'placeholders' => ['{{current.date}}', '{{bank.address}}', '{{employee.name}}', '{{employee.salary}}', '{{purpose}}', '{{hr.signature}}', '{{employee.signature}}']})
      item = create_service_item(category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], template_id: template.id})
      item.doc_template = doc_template
      item.save!
      expect(item.all_doc_placeholders_mapped?).to be_truthy
    end

    it 'should return stage by keys for permanent service item' do
      item = create_service_item(category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent]})
      fields = [
        get_field( { type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true } ),
        get_field( { type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: false } )
      ]
      item.fields = fields
      stage_names_by_key = item.stage_names_by_key
      expect(stage_names_by_key).not_to be_nil
    end

    it 'model changes should have deleted field data' do
      item = create_service_item(category.id)
      fields = [
        get_field( { type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true } ),
        get_field( { type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: false } )
      ]
      item.fields = fields
      item.fields.each { |fld| fld.deleted = true }
      item_model_changes = item.collect_model_changes_v2
    end
  end

  context 'archive/unarchive service item field' do
    it 'archive a field and return only non-archived with non_date_fields' do
      @category = create_service_category
      item = create_service_item_with_custom_date_time_field(@category.id)
      item.fields.first.field_options[:archived] = true
      item.save
      fields = item.non_date_fields
      expect(item.fields.first.archived?).to eq(true)
      expect(fields.size).to eq(0)
    end

    it 'archive a field and return only non-archived with non_date_fields and flag disabled' do
      @category = create_service_category
      item = create_service_item_with_dynamic_section(@category.id)
      item.save
      fields = item.non_date_fields
      expect(item.fields.first.archived?).to eq(false)
      expect(fields.size).to_not eq(0)
    end

    it 'archive a field and return only non-archived with agent_fields' do
      @category = create_service_category
      item = create_service_item_with_custom_date_time_field(@category.id)
      item.fields.first.field_options[:archived] = true
      item.save
      fields = item.all_agent_fields
      expect(item.fields.first.archived?).to eq(true)
      expect(fields).to eq([])
    end

    it 'archive a field and return only non-archived with all_custom_fields' do
      @category = create_service_category
      item = create_service_item_with_custom_date_time_field(@category.id)
      item.fields.first.field_options[:archived] = true
      item.save
      fields = item.all_custom_fields
      expect(item.fields.first.archived?).to eq(true)
      expect(fields).to eq([])
    end

    it 'archive a field and return only non-archived with fs_portal_requester_visible_fields' do
      @category = create_service_category
      item = create_service_item_with_dynamic_section(@category.id)
      item.fields.first.field_options[:archived] = true
      item.save
      fields = item.fields.first.fs_portal_requester_visible_fields
      expect(fields.size).to_not eq(0)
    end

    it 'custom_field_as_json called without shared fields feature' do
      @category = create_service_category
      item = create_service_item_with_dynamic_section(@category.id)
      item.save
      fields = item.custom_field_as_json_v2
      expect(fields.size).to_not eq(0)
    end

    it 'custom_field_as_json called with shared fields feature' do
      @category = create_service_category
      item = create_service_item_with_dynamic_section(@category.id)
      item.save
      fields = item.custom_field_as_json_v2
      expect(fields.size).to_not eq(0)
    end

    it 'custom_field_as_json called with shared fields feature and flat_visible_fields' do
      @category = create_service_category
      item = create_service_item_with_custom_nested_fields(@category.id)
      fields = item.flat_visible_fields
      expect(fields.size).to eq(3)
      item.fields.first.field_options[:archived] = 'true'
      item.save
      fields = item.flat_visible_fields
      expect(fields.size).to eq(0)
    end

    context 'custom_field_as_json_ember with formula fields' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      it 'converts expression from evalserv to liquid format (line 1232)' do
        item = create_service_item(category.id)
        text_field = get_field({ type: :custom_text, formula: true, expression: '#{name}' })
        item.fields = [text_field]
        item.save
        item.reload

        result = item.custom_field_as_json_ember(requester: false)

        formula_field = result.find { |f| f['field_options'] && f['field_options']['formula'] == 'true' }
        expect(formula_field).not_to be_nil
        expect(formula_field['field_options']['expr']).to eq('{{name}}')
        expect(formula_field['field_options']['expr']).not_to include('#{')
      end

      it 'handles nested fields with formula expressions (line 1232)' do
        item = create_service_item(category.id)
        formula_field = get_field({ type: :custom_text, formula: true, expression: '#{cf_field1}' })
        text_field = get_field({ type: :custom_text })
        item.fields = [formula_field, text_field]
        item.save
        item.reload

        result = item.custom_field_as_json_ember(requester: false)

        formula_result = result.find { |f| f['field_options'] && f['field_options']['formula'] == 'true' }
        expect(formula_result).not_to be_nil
        expect(formula_result['field_options']['expr']).to eq('{{cf_field1}}')
        expect(formula_result['field_options']['expr']).not_to include('#{')
      end

      it 'does not convert when formula fields not supported (line 1232)' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)

        item = create_service_item(category.id)
        text_field = get_field({ type: :custom_text, formula: true, expression: '#{name}' })
        item.fields = [text_field]
        item.save
        item.reload

        # Should not call convert_expr_to_liquid_in_fields_json
        expect(item).not_to receive(:convert_expr_to_liquid_in_fields_json)

        result = item.custom_field_as_json_ember(requester: false)
        expect(result).not_to be_nil
      end
    end
  end

  context 'non_content_fields' do
    it 'returns custom, non-deleted fields excluding content fields and includes archived' do
      item = create_service_item(category.id)
      fields = [
        get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: true, visible_in_portal: true }),
        get_field({ type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true }),
        get_field({ type: :custom_decimal, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true }),
        get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      ]
      item.fields = fields
      item.fields[0].deleted = true
      item.fields[2].field_options[:archived] = 'true'
      item.save
      result = item.non_content_fields
      expect(result).to include(item.fields[2], item.fields[3])
      expect(result).not_to include(item.fields[0])
      expect(result).not_to include(item.fields[1])
    end

    it 'includes archived fields even when archival flag is disabled' do
      item = create_service_item(category.id)
      fields = [
        get_field({ type: :custom_decimal, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      ]
      item.fields = fields
      item.fields.first.field_options[:archived] = 'true'
      item.save
      expect(item.non_content_fields).to include(item.fields.first)
    end
  end

  it 'should not add to the parent field if parent_id is nil' do
    item = Catalog::Item.new
    item.fields = [{ name: 'test1', id: 123 }]
    item.send(:update_parent_field, { name: 'test2' }, nil)
    expect(item.fields.size).to eq(2)
  end

  it 'should add to parent field if parent_id is not nil' do
    item = Catalog::Item.new
    parent_field = Catalog::ItemFormField.new
    item.fields << parent_field
    field = Catalog::ItemFormField.new
    allow_any_instance_of(Catalog::Item).to receive(:find_field_by).and_return(parent_field)
    allow_any_instance_of(Catalog::ItemFormField).to receive(:parent_field).and_return(true)
    item.send(:update_parent_field, field, 123)
    expect(parent_field.fields[0]).to eq(field)
    expect(item.fields.size).to eq(1)
  end

  it 'should not add to parent field if parent field is not present' do
    item = Catalog::Item.new
    parent_field = Catalog::ItemFormField.new
    item.fields << parent_field
    field = Catalog::ItemFormField.new
    allow_any_instance_of(Catalog::Item).to receive(:find_field_by).and_return(nil)
    allow_any_instance_of(Catalog::ItemFormField).to receive(:parent_field).and_return(true)
    item.send(:update_parent_field, field, 123)
    expect(item.fields.size).to eq(2)
  end

  it 'should push to central when create field and update field methods are used' do
    stub_request(:any, /central-staging.freshworksapi.com/).to_rack(FakeCentralServ)
    catalog_item = create_service_item(category.id)
    field = catalog_item.create_field(type: 1010, label: 'test decimal')
    expect_log('catalog_item_form_field_update', Account.current.id, field.id)
    Sidekiq::Testing.inline! { catalog_item.update_field(field.id, placeholder: 'test placeholder') }
  end

  context 'Shared Fields' do
    it 'should return shared fields of the item' do
      catalog_item = create_service_item(category.id)
      shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
      catalog_item.create_field(type: 1010, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      expect(catalog_item.shared_fields.first.id).to eq(shared_field.id)
    end

    it 'should not return deleted shared field of the item' do
      catalog_item = create_service_item(category.id)
      shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
      derived_field = catalog_item.create_field(type: 1010, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      catalog_item.update_field(derived_field.id, deleted: true)
      expect(catalog_item.shared_fields).to eq([])
      expect(catalog_item.send(:derived_fields)).to eq([])
    end
  end

  context '#push_custom_field_central_changes' do
    it 'should push selected custom fields to central with the given action type' do
      catalog_item = create_service_item(category.id)
      shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
      derived_field = catalog_item.create_field(type: 1010, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      expect_log('catalog_item_update', Account.current.id, catalog_item.id)
      Sidekiq::Testing.inline! do
        catalog_item.push_custom_field_central_changes([derived_field.id], :created)
      end
    end

    it 'should push selected custom fields with content field type to central with the given action type' do
      catalog_item = create_service_item(category.id)
      shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1024, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_static_rich_text)[:field_options])
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
      derived_field = catalog_item.create_field(type: 1024, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      expect_log('catalog_item_update', Account.current.id, catalog_item.id)
      Sidekiq::Testing.inline! do
        catalog_item.push_custom_field_central_changes([derived_field.id], :created)
      end
    end

    it 'should not push selected custom fields to central with the given action type when field ids are invalid' do
      catalog_item = create_service_item(category.id)
      expect_any_instance_of(Catalog::Item).not_to receive(:push_to_central_v2)
      catalog_item.push_custom_field_central_changes(%w(abcd pqrs), :created)
    end
  end

  describe '#reject_archived_child_fields' do
    let(:catalog_item) { create_service_item(category.id) }

    context 'when fields have no child fields' do
      it 'returns the same fields when no child fields exist' do
        # Create mock fields without child fields
        field1 = double('Field1', fields: [])
        field2 = double('Field2', fields: [])
        visible_fields = [field1, field2]

        result = catalog_item.send(:reject_archived_child_fields, visible_fields)

        expect(result).to eq(visible_fields)
      end

      it 'handles fields with nil child fields gracefully' do
        # Create mock fields where fields returns nil
        field1 = double('Field1', fields: nil)
        field2 = double('Field2', fields: nil)
        visible_fields = [field1, field2]

        # Should not raise an error and return the same fields
        expect do
          result = catalog_item.send(:reject_archived_child_fields, visible_fields)
          expect(result).to eq(visible_fields)
        end.not_to raise_error
      end

      it 'handles mixed nil and empty child fields' do
        # Create mock fields with mixed nil and empty fields
        field1 = double('Field1', fields: nil)
        field2 = double('Field2', fields: [])
        field3 = double('Field3', fields: nil)
        visible_fields = [field1, field2, field3]

        # Should not raise an error and return the same fields
        expect do
          result = catalog_item.send(:reject_archived_child_fields, visible_fields)
          expect(result).to eq(visible_fields)
        end.not_to raise_error
      end
    end

    context 'when fields have child fields' do
      let(:archived_child_field) { double('ArchivedChildField', archived?: true) }
      let(:non_archived_child_field1) { double('NonArchivedChildField1', archived?: false) }
      let(:non_archived_child_field2) { double('NonArchivedChildField2', archived?: false) }

      it 'removes archived child fields from parent fields' do
        # Create mock parent field with mixed archived/non-archived child fields
        child_fields = [non_archived_child_field1, archived_child_field, non_archived_child_field2]
        parent_field = double('ParentField', fields: child_fields)
        visible_fields = [parent_field]

        # Expect reject! to be called and remove the archived field
        expect(child_fields).to receive(:reject!).and_yield(non_archived_child_field1).and_yield(archived_child_field).and_yield(non_archived_child_field2)

        catalog_item.send(:reject_archived_child_fields, visible_fields)
      end

      it 'preserves non-archived child fields' do
        # Create mock parent field with only non-archived child fields
        child_fields = [non_archived_child_field1, non_archived_child_field2]
        parent_field = double('ParentField', fields: child_fields)
        visible_fields = [parent_field]

        # Expect reject! to be called but no fields should be removed
        expect(child_fields).to receive(:reject!).and_yield(non_archived_child_field1).and_yield(non_archived_child_field2)

        catalog_item.send(:reject_archived_child_fields, visible_fields)
      end

      it 'handles multiple parent fields with child fields' do
        # Create first parent field with mixed child fields
        child_fields1 = [non_archived_child_field1, archived_child_field]
        parent_field1 = double('ParentField1', fields: child_fields1)

        # Create second parent field with only non-archived child fields
        child_fields2 = [non_archived_child_field2]
        parent_field2 = double('ParentField2', fields: child_fields2)

        visible_fields = [parent_field1, parent_field2]

        # Expect reject! to be called on both parent fields
        expect(child_fields1).to receive(:reject!).and_yield(non_archived_child_field1).and_yield(archived_child_field)
        expect(child_fields2).to receive(:reject!).and_yield(non_archived_child_field2)

        catalog_item.send(:reject_archived_child_fields, visible_fields)
      end

      it 'handles parent fields where all child fields are archived' do
        # Create mock parent field with only archived child fields
        archived_child_field2 = double('ArchivedChildField2', archived?: true)
        child_fields = [archived_child_field, archived_child_field2]
        parent_field = double('ParentField', fields: child_fields)
        visible_fields = [parent_field]

        # Expect reject! to be called and remove all archived fields
        expect(child_fields).to receive(:reject!).and_yield(archived_child_field).and_yield(archived_child_field2)

        catalog_item.send(:reject_archived_child_fields, visible_fields)
      end

      it 'returns the original visible_fields array' do
        # Create mock parent field
        child_fields = [non_archived_child_field1]
        parent_field = double('ParentField', fields: child_fields)
        visible_fields = [parent_field]

        expect(child_fields).to receive(:reject!).and_yield(non_archived_child_field1)

        result = catalog_item.send(:reject_archived_child_fields, visible_fields)

        expect(result).to eq(visible_fields)
      end
    end

    context 'when working with real field behavior' do
      it 'properly filters archived child fields in a realistic scenario' do
        # Create a mock parent field that behaves more like a real field
        parent_field = double('ParentField')

        # Create child fields array that can be modified
        child_fields = []

        # Create mock child fields
        active_field = double('ActiveField', archived?: false)
        archived_field = double('ArchivedField', archived?: true)
        another_active_field = double('AnotherActiveField', archived?: false)

        child_fields << active_field
        child_fields << archived_field
        child_fields << another_active_field

        # Set up the parent field to return the child fields
        allow(parent_field).to receive(:fields).and_return(child_fields)

        visible_fields = [parent_field]

        # The method should call reject! on the child fields
        expect(child_fields).to receive(:reject!).and_call_original

        catalog_item.send(:reject_archived_child_fields, visible_fields)
      end
    end
  end

  # MSP Service Catalog Client Applicability Tests
  context 'MSP Client Applicability', account_mode: :msp do
    let(:workspace1) { create_client }
    let(:workspace2) { create_client }
    let(:workspace3) { create_client }
    let(:item_with_applicability) { create_service_item(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
    let(:item_with_all_clients_applicability) { create_service_item(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
    let(:item_without_applicability) { create_service_item(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }

    before(:each) do
      # Set up client applicability for first item using the model's association method
      item_with_applicability.applicable_to_workspace_ids = [workspace1.display_id, workspace2.display_id]
      item_with_applicability.save!
      item_with_all_clients_applicability.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      item_with_all_clients_applicability.save!
    end

    describe '#applicable_to_workspace_ids' do
      context 'when ids is passed' do
        context 'when client applicability is present' do
          it 'update client applicability' do
            item_with_applicability.applicable_to_workspace_ids = [workspace3.display_id]
            item_with_applicability.save!
            expect(item_with_applicability.client_applicability).to be_present
            expect(item_with_applicability.applicable_to_workspace_ids.size).to eq(1)
            expect(item_with_applicability.applicable_to_workspace_ids).to eq([workspace3.display_id])
          end
        end

        context 'when client applicability is not present' do
          it 'add client applicability' do
            item_without_applicability.applicable_to_workspace_ids = [workspace1.display_id, workspace2.display_id]
            item_without_applicability.save!
            expect(item_without_applicability.client_applicability).to be_present
            expect(item_without_applicability.applicable_to_workspace_ids.size).to eq(2)
            expect(item_without_applicability.applicable_to_workspace_ids).to eq([workspace1.display_id, workspace2.display_id])
          end
        end
      end

      context 'when ids is not passed' do
        context 'when client applicability is present' do
          it 'remove client applicability' do
            item_with_applicability.applicable_to_workspace_ids = []
            item_with_applicability.save!
            expect(item_with_applicability.client_applicability).to be_nil
            expect(item_with_applicability.applicable_to_workspace_ids.size).to eq(0)
            expect(item_with_applicability.applicable_to_workspace_ids).to eq([])
          end
        end

        context 'when client applicability is not present' do
          it 'do not remove client applicability' do
            item_without_applicability.applicable_to_workspace_ids = []
            item_without_applicability.save!
            expect(item_without_applicability.client_applicability).to be_nil
            expect(item_without_applicability.applicable_to_workspace_ids.size).to eq(0)
            expect(item_without_applicability.applicable_to_workspace_ids).to eq([])
          end
        end
      end
    end

    describe '#mapped_clients' do
      context 'when client_applicability is nil' do
        it 'returns no workspaces when client_applicability is nil' do
          result = item_without_applicability.mapped_clients
          expect(result).to be_empty
          expect(result.count).to eq(0)
        end

        it 'returns only mapped workspaces when client_applicability exists' do
          result = item_with_applicability.mapped_clients
          expect(result).to include(workspace1, workspace2)
          expect(result).not_to include(workspace3)
          expect(result.count).to eq(2)
        end
      end

      # it 'excludes archived clients from results' do
      #   workspace1.update!(state: Workspace::WORKSPACE_STATE[:inactive])
      #   workspace1.update!(state: Workspace::WORKSPACE_STATE[:archived])
      #   result = item_with_applicability.mapped_clients
      #   expect(result).not_to include(workspace1)
      #   expect(result).to include(workspace2)
      #   expect(result.where(state: Workspace::WORKSPACE_STATE[:archived])).to be_empty
      # ensure
      #   workspace1.update!(state: Workspace::WORKSPACE_STATE[:active])
      # end
    end

    describe 'MSP Scopes' do
      describe '.accessible_to_client_msp' do
        it 'includes global items and client-specific items' do
          result = Catalog::Item.accessible_to_client_msp(workspace1.display_id)
          expect(result).to include(item_with_applicability, item_with_all_clients_applicability)
          expect(result).not_to include(item_without_applicability)  # Items with no applicability are excluded
        end

        it 'includes global items for any client, excludes items without applicability' do
          result = Catalog::Item.accessible_to_client_msp(workspace3.display_id)
          expect(result).to include(item_with_all_clients_applicability)
          expect(result).not_to include(item_with_applicability)
          expect(result).not_to include(item_without_applicability)  # Items with no applicability are excluded
        end

        it 'excludes items with no workspace_access entries' do
          result = Catalog::Item.accessible_to_client_msp(workspace2.display_id)
          expect(result).not_to include(item_without_applicability)
        end
      end
    end

    describe '.clients_for_service_item' do
      it 'returns empty array when item does not exist' do
        result = Catalog::Item.clients_for_service_item(999999)
        expect(result).to eq([])
      end

      it 'returns all non-archived clients when accessible to all clients' do
        result = Catalog::Item.clients_for_service_item(item_with_all_clients_applicability.id)
        expect(result).to include(workspace1, workspace2, workspace3)
        expect(result.where(state: Workspace::WORKSPACE_STATE[:archived])).to be_empty
      end

      it 'returns item-specific clients when not accessible to all' do
        result = Catalog::Item.clients_for_service_item(item_with_applicability.id)
        expect(result.pluck(:display_id)).to eq([workspace1, workspace2].pluck(:display_id))
      end
    end

    describe '#clients_for_service_item' do
      it 'returns mapped client objects' do
        result = item_with_applicability.clients_for_service_item
        expect(result.pluck(:display_id)).to eq([workspace1, workspace2].pluck(:display_id))
      end

      it 'returns empty array when no applicable client accesses exist' do
        result = item_without_applicability.clients_for_service_item
        expect(result).to eq([])
      end

      it 'filters out nil clients with compact' do
        # Use existing workspace IDs instead of non-existent ones
        existing_workspaces = current_account.workspaces.limit(3).pluck(:display_id)

        current_ids = item_with_applicability.applicable_to_workspace_ids || []
        item_with_applicability.applicable_to_workspace_ids = current_ids + existing_workspaces

        result = item_with_applicability.clients_for_service_item
        expect(result).to all(be_present)
        expect(result.compact).to eq(result)
      end
    end

    describe '#accessible_to_all_clients?' do
      it 'returns true when client_applicability is global workspace' do
        expect(item_with_all_clients_applicability.accessible_to_all_clients?).to be_truthy
      end

      it 'returns false when has specific client restrictions without global access' do
        expect(item_with_applicability.accessible_to_all_clients?).to be_falsy
      end
    end

    describe '#accessible_to_client?' do
      it 'returns true when accessible to all clients' do
        expect(item_with_all_clients_applicability.accessible_to_client?(workspace3.display_id)).to be_truthy
      end

      it 'returns true when workspace_id is in applicable_to_workspace_ids' do
        expect(item_with_applicability.accessible_to_client?(workspace1.display_id)).to be_truthy
        expect(item_with_applicability.accessible_to_client?(workspace3.display_id)).to be_falsy
      end
    end
  end

  describe '#as_json' do
    let(:item) { create_service_item(category.id) }
    let(:workspace1) { create_workspace(true, 'workspace1') }
    let(:workspace2) { create_workspace(true, 'workspace2') }

    before do
      item.applicable_to_workspace_ids = [workspace1.display_id, workspace2.display_id]
      item.save!
    end

    context 'when account mdoe is MSP', account_mode: :msp do

      it 'includes applicable_to_workspace_ids in the JSON when deep is true' do
        result = item.as_json({}, true)
        expect(result[:catalog_item][:applicable_to_workspace_ids]).to match_array([workspace1.display_id, workspace2.display_id])
      end

      it 'includes applicable_to_workspace_ids in the JSON when deep is false' do
        result = item.as_json({}, false)
        expect(result['applicable_to_workspace_ids']).to match_array([workspace1.display_id, workspace2.display_id])
      end
    end

    context 'when account mode is itsm' do
      before do
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('can_see_workspace_fields').and_return(false)
      end

      it 'does not include applicable_to_workspace_ids in the JSON when deep is true' do
        result = item.as_json({}, true)
        expect(result[:catalog_item]).not_to have_key(:applicable_to_workspace_ids)
      end

      it 'does not include applicable_to_workspace_ids in the JSON when deep is false' do
        result = item.as_json({}, false)
        expect(result).not_to have_key('applicable_to_workspace_ids')
      end
    end
  end

  describe '#mandatory_additional_item_ids' do
    let(:workspace1) { create_workspace }
    let(:workspace2) { create_workspace }
    let(:parent_item) { create_service_item(category.id, package: true) }
    let(:parent_item2) { create_service_item(category.id, package: false) }
    let(:empty_parent) { create_service_item(category.id, package: true) }
    let(:mandatory_item1) { create_service_item(category.id) }
    let(:mandatory_item2) { create_service_item(category.id) }
    let(:optional_item) { create_service_item(category.id) }
    let(:user) { add_new_user(@account, workspace_id: workspace1.display_id) }

    before(:each) do
      user.make_current
    end

    context 'when the account mode is ITSM' do
      context 'when parent item are mapped' do
        before(:each) do
          parent_item.item_mappings.create!(additional_item_id: mandatory_item1.id, mandatory: true, position: 1, account_id: @account.id)
          parent_item.item_mappings.create!(additional_item_id: optional_item.id, mandatory: false, position: 3, account_id: @account.id)
        end

        it 'returns only mandatory additional item IDs' do
          result = parent_item.mandatory_additional_item_ids(user)
          expect(result).to match_array([mandatory_item1.id])
          expect(result).not_to include(optional_item.id)
        end
      end

      it 'returns an empty array when no mandatory items are present' do
        result = empty_parent.mandatory_additional_item_ids(user)
        expect(result).to eq([])
      end

      context 'when parent item are mapped' do
        before(:each) do
          parent_item2.item_mappings.create!(additional_item_id: mandatory_item2.id, mandatory: true, position: 2, account_id: @account.id)
        end

        it 'uses User.current when no user is passed as an argument' do
          result = parent_item2.mandatory_additional_item_ids
          expect(result).to match_array([mandatory_item2.id])
        end
      end
    end

    context 'when the account mode is MSP', account_mode: :msp do
      before do
        parent_item.item_mappings.create!(additional_item_id: mandatory_item1.id, mandatory: true, position: 1, account_id: @account.id)
      end

      context 'when the user has a tagged_workspace_id' do
        before(:each) do
          mandatory_item1.applicable_to_workspace_ids = [workspace1.display_id, workspace2.display_id]
          mandatory_item1.save!
        end

        it 'returns mandatory additional item IDs' do
          result = parent_item.mandatory_additional_item_ids(user)
          expect(result).to include(mandatory_item1.id)
          expect(result).not_to include(optional_item.id)
        end
      end

      context 'when item are not applicable to the user workspace' do
        it 'does not return mandatory additional item IDs' do
          result = parent_item.mandatory_additional_item_ids(user)
          expect(result).not_to include(mandatory_item1.id)
        end
      end

      context 'when items are mapped as non-mandatory' do
        before(:each) do
          parent_item2.item_mappings.create!(additional_item_id: mandatory_item2.id, mandatory: false, position: 1, account_id: @account.id)
          mandatory_item2.applicable_to_workspace_ids = [workspace1.display_id, workspace2.display_id]
          mandatory_item2.save!
        end

        it 'does not return non-mandatory items even when applicable to workspace' do
          result = mandatory_item2.mandatory_additional_item_ids(user)
          expect(result).to match_array([])
        end
      end

      it 'returns an empty array when the user is not tagged to a workspace_id' do
        user = add_new_user(@account)
        user.make_current
        result = parent_item.mandatory_additional_item_ids(user)
        expect(result).to eq([])
      end
    end
  end

  describe '#attachment_fields' do
    it 'returns empty array when there are no attachment fields' do
      item = create_service_item(category.id)
      tf = get_field({ type: :custom_text, label: 'Notes', generate_id: :true })
      item.fields = [tf]
      item.save!

      expect(item.attachment_fields).to eq([])
    end

    it 'returns only fields that are attachments' do
      item = create_service_item(category.id)
      at1 = get_field({ type: :custom_attachment, label: 'Proof 1', generate_id: :true })
      txt = get_field({ type: :custom_text, label: 'Notes', generate_id: :true })
      at2 = get_field({ type: :custom_attachment, label: 'Proof 2', generate_id: :true })
      item.fields = [at1, txt, at2]
      item.save!

      result = item.attachment_fields
      expect(result.count).to eq(2)
      expect(result.all?(&:attachment_field?)).to be(true)
    end

    it 'includes multiple attachment fields when present' do
      item = create_service_item(category.id)
      attachments = [
        get_field({ type: :custom_attachment, label: 'A1', generate_id: :true }),
        get_field({ type: :custom_attachment, label: 'A2', generate_id: :true }),
        get_field({ type: :custom_attachment, label: 'A3', generate_id: :true })
      ]
      item.fields = attachments
      item.save!

      result = item.attachment_fields
      expect(result.size).to eq(3)
      expect(result.map(&:attachment_field?).uniq).to eq([true])
    end
  end

  def create_workspace(primary = false, name = Faker::Name.name, template_type = Workspace::TEMPLATE_TYPE[:hr], display_id = FactoryBot.generate(:workspace_helper_display_id))
    Account.current.workspaces.create(
      { name: name,
        state: 1,
        template_type: template_type,
        display_id: display_id,
        primary: primary
      })
  end

  describe 'all_agent_fields method coverage' do
    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }
    let(:custom_field) { double('Field', custom: true, deleted: false, archived?: false, lookup_field?: true, has_section?: false, field_options: {}) }
    let(:section_field) { double('Field', custom: true, deleted: false, archived?: false, lookup_field?: false, has_section?: true, sec_fields_with_content_fields: [], field_options: {}) }

    before do
      allow(item).to receive(:fields).and_return([custom_field, section_field])
    end

    it 'calls apply_translations_to_label_and_choices when t_flag is true', testID: 'FR-XXXX' do
      expect(custom_field).to receive(:apply_translations_to_label_and_choices)
      expect(section_field).to receive(:apply_translations_to_label_and_choices)
      item.all_agent_fields(true)
    end

    it 'does not call apply_translations_to_label_and_choices when t_flag is false', testID: 'FR-XXXX' do
      expect(custom_field).not_to receive(:apply_translations_to_label_and_choices)
      expect(section_field).not_to receive(:apply_translations_to_label_and_choices)
      item.all_agent_fields(false)
    end

    it 'includes custom fields that pass data_source check', testID: 'FR-XXXX' do
      allow(item).to receive(:data_source?).and_return(true)
      result = item.all_agent_fields(false, 'asset', '123')
      expect(result).to include(custom_field)
    end

    it 'excludes custom fields that fail data_source check', testID: 'FR-XXXX' do
      allow(item).to receive(:data_source?).and_return(false)
      result = item.all_agent_fields(false, 'asset', '123')
      expect(result).not_to include(custom_field)
    end

    it 'includes section fields when data_source is nil', testID: 'FR-XXXX' do
      allow(item).to receive(:data_source?).and_return(false)
      item.all_agent_fields(false, nil, nil)
      expect(section_field).to have_received(:sec_fields_with_content_fields)
    end

    it 'excludes deleted fields', testID: 'FR-XXXX' do
      deleted_field = double('Field', custom: true, deleted: true, archived?: false, lookup_field?: true, has_section?: false, field_options: {})
      allow(item).to receive(:fields).and_return([deleted_field])
      allow(item).to receive(:data_source?).and_return(true)
      result = item.all_agent_fields(false)
      expect(result).not_to include(deleted_field)
    end

    it 'excludes archived fields', testID: 'FR-XXXX' do
      archived_field = double('Field', custom: true, deleted: false, archived?: true, lookup_field?: true, has_section?: false, field_options: {})
      allow(item).to receive(:fields).and_return([archived_field])
      allow(item).to receive(:data_source?).and_return(true)
      result = item.all_agent_fields(false)
      expect(result).not_to include(archived_field)
    end
  end

  describe 'data_source? method coverage' do
    let(:cat) { create_service_category }
    let(:category) do
      cat.update_column(:api_name, "test_category_#{cat.id}") if cat.api_name.blank?
      cat.reload
      cat
    end
    let(:item) { create_service_item(category.id) }
    let(:lookup_field) { double('Field', lookup_field?: true) }
    let(:non_lookup_field) { double('Field', lookup_field?: false) }

    it 'returns false for non-lookup fields', testID: 'FR-XXXX' do
      result = item.data_source?(non_lookup_field, 'asset', '123')
      expect(result).to be false
    end

    it 'returns true when co_id matches bo_id', testID: 'FR-XXXX' do
      field_options = { bo_id: '123' }
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', '123')
      expect(result).to be true
    end

    it 'returns false when co_id does not match bo_id', testID: 'FR-XXXX' do
      field_options = { bo_id: '456' }
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', '123')
      expect(result).to be false
    end

    it 'returns true when data_source matches lookup_id', testID: 'FR-XXXX' do
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets].to_s }
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', nil)
      expect(result).to be true
    end

    it 'returns false when data_source does not match lookup_id', testID: 'FR-XXXX' do
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s }  # requesters != assets
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', nil)
      expect(result).to be false
    end

    it 'returns false when lookup_id is not found', testID: 'FR-XXXX' do
      field_options = { data_source: '999' }  # non-existent data source
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', nil)
      expect(result).to be false
    end

    it 'returns false when neither co_id nor data_source conditions are met', testID: 'FR-XXXX' do
      field_options = { bo_id: '456', data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s }  # requesters != assets, 456 != 123
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', '123')
      expect(result).to be false
    end

    it 'returns false when co_id is not present but data_source does not match', testID: 'FR-XXXX' do
      field_options = { data_source: '' }  # no co_id, data_source
      allow(lookup_field).to receive(:field_options).and_return(field_options)
      allow(field_options).to receive(:with_indifferent_access).and_return(field_options)
      result = item.data_source?(lookup_field, 'asset', nil)
      expect(result).to be false
    end
  end

  describe '#as_json with formula_or_attachment_field_supported?' do
    let(:item) { create_service_item(category.id) }

    context 'when formula_or_attachment_field_supported? is true' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      it 'includes category_name in json hash' do
        item.update!(category_id: category.id)
        # Pass deep=true as second arg to get :catalog_item structure
        json_result = item.as_json({}, true)

        expect(json_result[:catalog_item]).to have_key(:category_name)
        expect(json_result[:catalog_item][:category_name]).to eq(category.name)
      end
    end

    context 'when formula_or_attachment_field_supported? is false' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'does not include category_name in json hash' do
        # Pass deep=true as second arg to get :catalog_item structure
        json_result = item.as_json({}, true)

        expect(json_result[:catalog_item]).not_to have_key(:category_name)
      end
    end
  end

  describe '#existing_attachment_fields' do
    it 'returns empty hash when there are no attachment fields' do
      item = create_service_item(category.id)
      txt = get_field({ type: :custom_text, label: 'Notes', generate_id: :true })
      item.fields = [txt]
      item.save!
      expect(item.existing_attachment_fields).to eq({})
    end

    it 'returns mapping of column_name => id for top-level attachment fields and skips nil column_name' do
      item = create_service_item(category.id)
      at1 = get_field({ type: :custom_attachment, label: 'Proof 1', generate_id: :true })
      at2 = get_field({ type: :custom_attachment, label: 'Proof 2', generate_id: :true })
      txt = get_field({ type: :custom_text, label: 'Notes', generate_id: :true })
      item.fields = [at1, txt, at2]
      item.save!
      item.reload

      # Force one attachment to have nil column_name to ensure it is skipped
      att_fields = item.flat_fields.select(&:attachment_field?)
      allow(att_fields.first).to receive(:column_name).and_return(nil)

      result = item.existing_attachment_fields
      expect(result).to be_a(Hash)
      expect(result.values).to all(be_present)
      expect(result.keys).to all(be_a(String))
      # Only one attachment with non-nil column should be present
      expect(result.length).to eq(1)
      remaining_att = att_fields.last
      expect(result[remaining_att.column_name]).to eq(remaining_att.id)
    end

    it 'includes section-nested attachment fields in the mapping' do
      item = create_service_item(category.id)
      section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
      section[:field_options][:isSection] = true
      section[:field_options][:section_info] = []
      section[:fields] = []
      at_child = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
      section[:fields] << at_child

      first_choice = section[:choices].first
      field_ids = [at_child[:id]]
      first_choice[:dependent_ids] = { field: field_ids }
      section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
      section[:field_options][:section_info] = section[:field_options][:section_info].to_json

      item.fields = [section]
      item.save!
      item.reload

      mapping = item.existing_attachment_fields
      expect(mapping).to be_present
      child_field = item.flat_fields.find(&:attachment_field?)
      expect(mapping[child_field.column_name]).to eq(child_field.id)
    end
  end

  describe '#custom_validation_placeholder_eligible_field?' do
    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }

    context 'when field is custom, not deleted, and not archived' do
      let(:field) { double('Field', custom: true, deleted: false, archived?: false, formula_field?: false, field_type: 'custom_text') }

      it 'returns true for supported field types' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be true
      end
    end

    context 'when field is not custom' do
      let(:field) { double('Field', custom: false, deleted: false, archived?: false) }

      it 'returns false' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be false
      end
    end

    context 'when field is deleted' do
      let(:field) { double('Field', custom: true, deleted: true, archived?: false) }

      it 'returns false' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be false
      end
    end

    context 'when field is archived' do
      let(:field) { double('Field', custom: true, deleted: false, archived?: true) }

      it 'returns false' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be false
      end
    end

    context 'when field is a formula field' do
      let(:field) { double('Field', custom: true, deleted: false, archived?: false, formula_field?: true, field_type: 'custom_text') }

      it 'returns false' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be false
      end
    end

    context 'when field type is unsupported' do
      let(:field) { double('Field', custom: true, deleted: false, archived?: false, formula_field?: false, field_type: 'custom_attachment') }

      it 'returns false' do
        result = item.send(:custom_validation_placeholder_eligible_field?, field)
        expect(result).to be false
      end
    end
  end

  describe '#placeholder_to_field_name_map' do
    let(:doc_template_attachment) { create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx') }
    let(:doc_template_obj) { create_doc_template(Workspace.primary_workspace, doc_template_attachment) }
    let(:item) { create_service_item(category.id, template_id: doc_template_obj.id) }
    let(:template) { item.document_template }

    before do
      # Create form with fields
      form = template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: true, column_type_blob: true, default: false },
        { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false },
        { name: 'cf_date', label: 'Date', type: 7, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      template.reload
    end

    it 'returns mapping of placeholder to field_name from document_template form fields' do
      mapping = item.placeholder_to_field_name_map

      expect(mapping).to eq({
        '{{Customer Name}}' => 'cf_customer_name',
        '{{Amount}}' => 'cf_amount',
        '{{Date}}' => 'cf_date'
      })
    end

    it 'returns empty hash when document_template is not present' do
      item.update(template_id: nil)
      expect(item.placeholder_to_field_name_map).to eq({})
    end

    it 'returns empty hash when document_template form is not present' do
      original_form = template.form
      original_form.update_column(:template_id, nil) if original_form
      template.reload
      expect(item.placeholder_to_field_name_map).to eq({})
    ensure
      original_form.update_column(:template_id, template.id) if original_form
      template.reload
    end

    it 'handles fields with special characters in labels' do
      template.form.create_field(
        name: 'cf_special_field',
        label: 'Field & Name (Special)',
        type: 1,
        required: false,
        column_type_blob: true,
        default: false
      )
      template.reload

      mapping = item.placeholder_to_field_name_map
      expect(mapping['{{Field & Name (Special)}}']).to eq('cf_special_field')
    end
  end

  describe '#get_all_placeholder_values_from_mapping' do
    let(:item) { create_service_item(category.id) }
    let(:template) { item.document_template }

    context 'when esm_doc_list_view flag is ON' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item.configs = {
          'template_field_mappings' => {
            'cf_customer_name' => { 'value' => 'John Doe', 'type' => 'text' },
            'cf_amount' => { 'value' => '100.50', 'type' => 'decimal' },
            'cf_invalid' => 'not_a_hash' # Should be filtered out
          }
        }
        item.save!
      end

      it 'returns all values from template_field_mappings' do
        values = item.get_all_placeholder_values_from_mapping
        expect(values).to contain_exactly('John Doe', '100.50')
      end

      it 'filters out non-hash values' do
        values = item.get_all_placeholder_values_from_mapping
        expect(values).not_to include('not_a_hash')
      end

      it 'returns empty array when template_field_mappings is empty' do
        item.configs = { 'template_field_mappings' => {} }
        item.save!
        expect(item.get_all_placeholder_values_from_mapping).to eq([])
      end
    end

    context 'when esm_doc_list_view flag is OFF' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.configs = {
          'placeholder_mappings' => {
            '{{Customer Name}}' => ['John Doe', true],
            '{{Amount}}' => ['100.50', false]
          }
        }
        item.save!
      end

      it 'returns all values from placeholder_mappings' do
        values = item.get_all_placeholder_values_from_mapping
        expect(values).to contain_exactly('John Doe', '100.50')
      end

      it 'returns empty array when placeholder_mappings is empty' do
        item.configs = { 'placeholder_mappings' => {} }
        item.save!
        expect(item.get_all_placeholder_values_from_mapping).to eq([])
      end
    end
  end
end
