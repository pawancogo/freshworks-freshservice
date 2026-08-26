# frozen_string_literal: true
require_relative '../../spec_helper'

describe Catalog::ItemsHelper, type: :helper do
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include Itil::PlaceHoldersHelper

  context 'when creating placeholder fields for document generation' do
    it 'should remove {{approval.comments}} placeholder and replace it with {{approval.comments_text}}' do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      object_with_items_helper = Object.new.extend(Catalog::ItemsHelper).extend(Itil::PlaceHoldersHelper)
      placeholders = {
        tickets: [
          ['{{ticket.id}}', I18n.t('custom_reports.ticket.field.display_id'), '', 'ticket_id'],
          ['{{approval.comments}}', I18n.t('itil.email_notifications.placeholders.approval_comments'), I18n.t('itil.email_notifications.placeholders.approval_comments'), 'approval_comments'],
          ['{{approval.last_approver_name}}', I18n.t('itil.email_notifications.placeholders.last_approver_name'), I18n.t('itil.email_notifications.placeholders.last_approver_name'), 'last_approver_name', { nested: [] }],
        ],
        requester: [
          ['{{ticket.requester.name}}', I18n.t('contact_name'), '', 'ticket_requester_name']
        ],
        requested_for: [
          ['{{ticket.actual_requester.name}}', I18n.t('requested_for_name'), '', 'ticket_requester_name']
        ],
        ticket_fields: []
      }
      allow(object_with_items_helper).to receive(:ticket_placeholders).and_return(placeholders)
      mock_additional_placeholder_generators(object_with_items_helper)

      document_generator_fields = object_with_items_helper.document_generator_fields

      approval_comments_index = document_generator_fields[:tickets].find_index { |ticket| ticket[0] == '{{approval.comments}}' }
      last_approver_name_index = document_generator_fields[:tickets].find_index { |ticket| ticket[0] == '{{approval.last_approver_name}}' }
      last_approval_remark_index = document_generator_fields[:tickets][last_approver_name_index][4][:nested].find_index { |ticket| ticket[0] == '{{approval.last_approval_remark}}' }
      last_approval_remark_index_placeholder = document_generator_fields[:tickets][last_approver_name_index][4][:nested][last_approval_remark_index]
      last_approval_status_index = document_generator_fields[:tickets][last_approver_name_index][4][:nested].find_index { |ticket| ticket[0] == '{{approval.last_approval_status}}' }
      last_approval_status_index_placeholder = document_generator_fields[:tickets][last_approver_name_index][4][:nested][last_approval_status_index]

      expect(approval_comments_index).to be nil
      expect(last_approval_remark_index).not_to be nil
      expect(last_approval_remark_index_placeholder).to eq(['{{approval.last_approval_remark}}',
                                                   I18n.t('itil.email_notifications.placeholders.last_approval_remark'),
                                                   I18n.t('itil.email_notifications.placeholders.last_approval_remark'),
                                                   'last_approval_remark',
                                                   { field_type: 'paragraph' }])
      expect(last_approval_status_index).not_to be nil
      expect(last_approval_status_index_placeholder).to eq(['{{approval.last_approval_status}}',
                                                            I18n.t('itil.email_notifications.placeholders.last_approval_status'),
                                                            I18n.t('itil.email_notifications.placeholders.last_approval_status'),
                                                            'last_approval_status',
                                                            { field_type: 'text' }])
    end

    it 'should returns html placeholders' do
      object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
      application_helper = Object.new.extend(ApplicationHelper)
      allow(object_with_items_helper).to receive(:current_account).and_return(@account)
      allow(application_helper).to receive(:current_account).and_return(@account)
      allow(object_with_items_helper).to receive(:ticket_placeholders).and_return(application_helper.ticket_placeholders(false, true))
      allow(object_with_items_helper).to receive(:add_last_approval_placeholders).and_return(nil)
      allow(object_with_items_helper).to receive(:add_placeholders_details).and_return(%w[mocked placeholder values some_key])
      allow(object_with_items_helper).to receive(:associated_asset_placeholders).and_return(nil)
      allow(object_with_items_helper).to receive(:add_requester_placeholders).and_return(nil)
      document_generator_fields = object_with_items_helper.document_generator_fields
      expect(document_generator_fields[:service_item].count).to eq(5)
      expect(document_generator_fields[:system_fields].count).to eq(2)
    end
  end

  describe '#default_clients_options' do
    it 'should return the default clients options' do
      object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
      allow(object_with_items_helper).to receive(:current_account).and_return(@account)
      expect(object_with_items_helper.default_clients_options).to eq([['None', 'none'], ['All clients', 'all_clients'], ['Specific clients', 'specific_clients']])
    end
  end

  describe '#subject_place_holders' do
    let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper).extend(Itil::PlaceHoldersHelper) }

    context 'when item is a new record' do
      let(:item) { Catalog::Item.new }
      it 'returns only default placeholders without custom fields' do
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('subject_place_holders').and_return({
          service_item: [['{{item.name}}', 'Item Name', '', 'item_name']],
          custom_fields: []
        })

        result = helper_object.subject_place_holders(item)
        expect(result[:custom_fields]).to eq([])
        expect(result[:service_item]).not_to be_empty
      end
    end

    context 'when item has various field types' do
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      before do
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('subject_place_holders').and_return({
          service_item: [['{{item.name}}', 'Item Name', '', 'item_name']],
          custom_fields: []
        })
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
      end

      it 'includes text fields in placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Test Text Field',
          custom: true,
          required: false,
          visible: true
        )

        result = helper_object.subject_place_holders(item)
        expect(result[:custom_fields].length).to eq(1)
        expect(result[:custom_fields].first[1]).to eq('Test Text Field')
      end

      it 'excludes paragraph fields from placeholders' do
        paragraph_field = double('ParagraphField',
          name: 'paragraph_field',
          label: 'Test Paragraph',
          field_type: :custom_paragraph,
          has_section?: false
        )
        allow(item).to receive(:subject_placeholder_eligible_fields).and_return([paragraph_field])
        result = helper_object.subject_place_holders(item)
        expect(result[:custom_fields]).to be_empty
      end

      it 'excludes RTE fields from placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'Rich Text Field',
          custom: true,
          required: false,
          visible: true
        )
        result = helper_object.subject_place_holders(item)
        expect(result[:custom_fields]).to be_empty
      end

      it 'excludes attachment fields from placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment Field',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'max_attachment_limit' => '5' }
        )
        result = helper_object.subject_place_holders(item)
        expect(result[:custom_fields]).to be_empty
      end

      it 'includes formula fields in placeholders' do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Formula Field',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'formula' => 'true', 'expr' => "concat('Test','World')" }
        )
        result = helper_object.subject_place_holders(item.reload)
        expect(result[:custom_fields].length).to eq(1)
        expect(result[:custom_fields].first[1]).to eq('Formula Field')
      end

      it 'handles section fields and excludes RTE and attachment fields within sections' do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        section_field = item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Section Field',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'isSection' => 'true' }
        )

        # Add a text field inside section
        text_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Text in Section',
          custom: true,
          required: false,
          visible: true
        )
        section_field.fields << text_in_section

        # Add RTE field inside section
        rte_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'RTE in Section',
          custom: true,
          required: false,
          visible: true
        )
        section_field.fields << rte_in_section

        # Add attachment field inside section
        attachment_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment in Section',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'max_attachment_limit' => '3' }
        )
        section_field.fields << attachment_in_section

        item.save!

        result = helper_object.subject_place_holders(item.reload)
        # Should include section field and text field, but exclude RTE and attachment
        expect(result[:custom_fields].length).to be >= 1
        field_labels = result[:custom_fields].map { |f| f[1] }
        expect(field_labels).not_to include('RTE in Section')
        expect(field_labels).not_to include('Attachment in Section')
      end

      it 'filters RTE and attachment fields within sections' do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Section with Mixed Fields',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'isSection' => 'true' }
        )

        text_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Text Field Inside',
          name: 'Text Field Inside',
          custom: true,
          required: false,
          visible: true
        )

        rte_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'RTE Inside',
          custom: true,
          required: false,
          visible: true
        )

        attachment_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment Inside',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'max_attachment_limit' => '2' }
        )

        item.save!
        item.custom_fields.last.sec_fields << text_field
        item.custom_fields.last.sec_fields << rte_field
        item.custom_fields.last.sec_fields << attachment_field

        result = helper_object.subject_place_holders(item)
        field_labels = result[:custom_fields].map { |f| f[1] }

        expect(field_labels).to include('Section with Mixed Fields')
        expect(field_labels).to include('Text Field Inside')
        expect(field_labels).not_to include('RTE Inside')
        expect(field_labels).not_to include('Attachment Inside')
      end
    end
  end

  describe '#document_generation_place_holders' do
    let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper).extend(Itil::PlaceHoldersHelper) }

    context 'when item has section fields with RTE and attachment fields' do
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      before do
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('subject_place_holders').and_return({
          service_item: [['{{item.name}}', 'Item Name', '', 'item_name']],
          custom_fields: []
        })
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
      end

      it 'includes RTE and attachment fields within sections for document generation' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Document Section',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'isSection' => 'true' }
        )

        text_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Text in Section',
          name: 'Text in Section',
          custom: true,
          required: false,
          visible: true,
          deleted: false
        )

        rte_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'RTE in Section',
          name: 'RTE in Section',
          custom: true,
          required: false,
          visible: true,
          deleted: false
        )

        attachment_in_section = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment in Section',
          name: 'Attachment in Section',
          custom: true,
          required: false,
          visible: true,
          deleted: false,
          field_options: { 'max_attachment_limit' => '3' }
        )

        item.save!
        item.custom_fields.last.sec_fields << text_in_section
        item.custom_fields.last.sec_fields << rte_in_section
        item.custom_fields.last.sec_fields << attachment_in_section

        result = helper_object.document_generation_place_holders(item)
        field_labels = result[:custom_fields].map { |f| f[1] }

        expect(field_labels).to include('Document Section')
        expect(field_labels).to include('Text in Section')
        expect(field_labels).to include('RTE in Section')
        expect(field_labels).to include('Attachment in Section')
      end

      it 'excludes static rich text fields from sections in document generation' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Section with Static RTE',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'isSection' => 'true' }
        )

        static_rte = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text],
          label: 'Static RTE',
          name: 'Static RTE',
          custom: true,
          required: false,
          visible: true,
          deleted: false
        )

        item.save!
        item.custom_fields.last.sec_fields << static_rte

        result = helper_object.document_generation_place_holders(item)
        field_labels = result[:custom_fields].map { |f| f[1] }

        expect(field_labels).to include('Section with Static RTE')
        expect(field_labels).not_to include('Static RTE')
      end
    end
  end

  describe '#formula_placeholders' do
    let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    before do
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('formula_default_placeholders').and_return([
        ['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'],
        ['{{category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name'],
        ['{{cost}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost'],
        ['{{short_description}}', I18n.t('catalog.category.item.short_description'), '', 'item_short_description'],
        ['{{delivery_time}}', I18n.t('catalog.category.item.estimated_delivery'), '', 'item_delivery_time']
      ])
    end

    context 'when item is a new record' do
      let(:item) { Catalog::Item.new }

      it 'returns only default placeholders without custom fields' do
        result = helper_object.formula_placeholders(item)
        expect(result).to be_a(Hash)
        expect(result[:service_item]).to be_a(Array)
        expect(result[:service_item].length).to eq(5)
        expect(result[:service_item].first).to eq(['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'])
      end
    end

    context 'when item has various field types' do
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      it 'includes text fields in formula placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Text Field',
          custom: true,
          required: false,
          visible: true
        )
        result = helper_object.formula_placeholders(item)
        expect(result[:service_item].length).to be > 3
        field_labels = result[:service_item].map { |f| f[1] }
        expect(field_labels).to include('Text Field')
      end

      it 'paragraph fields from formula placeholders' do
        paragraph_field = double('ParagraphField',
          name: 'paragraph_field',
          label: 'Test Paragraph',
          field_type: :custom_paragraph,
          has_section?: false,
          dependent?: false
        )
        allow(item).to receive(:formula_placeholder_eligible_fields).and_return([paragraph_field])
        result = helper_object.formula_placeholders(item)
        # Should only have default placeholders (5) and 1 custom paragraph field
        expect(result[:service_item].length).to eq(6)
        field_labels = result[:service_item].map { |f| f[1] }
        expect(field_labels).to include('Test Paragraph')
      end

      it 'excludes RTE fields from formula placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'RTE Field',
          custom: true,
          required: false,
          visible: true
        )

        result = helper_object.formula_placeholders(item)
        field_labels = result[:service_item].map { |f| f[1] }
        expect(field_labels).not_to include('RTE Field')
      end

      it 'excludes attachment fields from formula placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment Field',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'max_attachment_limit' => '5' }
        )

        result = helper_object.formula_placeholders(item)
        field_labels = result[:service_item].map { |f| f[1] }
        expect(field_labels).not_to include('Attachment Field')
      end

      it 'excludes formula fields from formula placeholders' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Formula Field',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'formula' => 'true', 'expr' => "concat('Test')" }
        )

        result = helper_object.formula_placeholders(item)
        field_labels = result[:service_item].map { |f| f[1] }
        expect(field_labels).not_to include('Formula Field')
      end

      it 'returns hash with service_item key containing array of arrays with nested values' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Test Field',
          custom: true,
          required: false,
          visible: true
        )

        result = helper_object.formula_placeholders(item)
        expect(result).to be_a(Hash)
        expect(result).to have_key(:service_item)
        expect(result[:service_item]).to be_a(Array)
        result[:service_item].each do |placeholder|
          expect(placeholder).to be_a(Array)
          expect(placeholder.length).to be >= 4
          expect(placeholder.last).to have_key(:nested) if placeholder.length > 4
        end
      end

      it 'handles section fields and excludes RTE, attachment, and formula fields within sections' do
        item.create_field(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Section with Mixed Fields',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'isSection' => 'true' }
        )

        text_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Text Field Inside',
          name: 'Text Field Inside',
          custom: true,
          required: false,
          visible: true
        )

        rte_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
          label: 'RTE Inside',
          custom: true,
          required: false,
          visible: true
        )

        attachment_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          label: 'Attachment Inside',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'max_attachment_limit' => '2' }
        )

        formula_field = Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          label: 'Formula in Section',
          custom: true,
          required: false,
          visible: true,
          field_options: { 'formula' => 'true', 'expr' => "concat('Test')" }
        )

        item.save!
        item.custom_fields.last.sec_fields << text_field
        item.custom_fields.last.sec_fields << rte_field
        item.custom_fields.last.sec_fields << attachment_field
        item.custom_fields.last.sec_fields << formula_field

        result = helper_object.formula_placeholders(item)
        field_labels = result[:service_item].map { |f| f[1] }

        expect(field_labels).to include('Section with Mixed Fields')
        expect(field_labels).to include('Text Field Inside')
        expect(field_labels).not_to include('RTE Inside')
        expect(field_labels).not_to include('Attachment Inside')
        expect(field_labels).not_to include('Formula in Section')
      end
    end

    context 'when using WorkspaceStrategies formula placeholders' do
      let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }
      let(:item) { Catalog::Item.new }

      before do
        allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
      end

      it 'returns actual formula default placeholders from WorkspaceStrategies in ITSM mode' do
        result = helper_object.formula_placeholders(item)

        expect(result[:service_item]).to be_an(Array)
        expect(result[:service_item].length).to eq(5)

        expect(result[:service_item]).to include(['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'])
        expect(result[:service_item]).to include(['{{category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name'])
        expect(result[:service_item]).to include(['{{cost}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost'])
        expect(result[:service_item]).to include(['{{short_description}}', I18n.t('catalog.category.item.short_description'), '', 'item_short_description'])
        expect(result[:service_item]).to include(['{{delivery_time}}', I18n.t('catalog.category.item.estimated_delivery'), '', 'item_delivery_time'])
      end

      it 'returns actual formula default placeholders from WorkspaceStrategies in MSP mode', account_mode: :msp do
        result = helper_object.formula_placeholders(item)

        expect(result[:service_item]).to be_an(Array)
        expect(result[:service_item].length).to eq(5)

        expect(result[:service_item]).to include(['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'])
        expect(result[:service_item]).to include(['{{category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name'])
        expect(result[:service_item]).to include(['{{cost}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost'])
        expect(result[:service_item]).to include(['{{short_description}}', I18n.t('catalog.category.item.short_description'), '', 'item_short_description'])
        expect(result[:service_item]).to include(['{{delivery_time}}', I18n.t('catalog.category.item.estimated_delivery'), '', 'item_delivery_time'])
      end

      it 'calls WorkspaceStrategies::Helpers::ServiceCatalog.fetch with formula_default_placeholders' do
        expect(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('formula_default_placeholders').and_call_original

        helper_object.formula_placeholders(item)
      end
    end
  end

  describe '#render_field_for_formula_placeholder' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    context 'when field name has numeric suffix' do
      let(:field) { double('Field', name: 'test_field_123', label: 'Test Field', field_type: 'custom_text') }

      it 'strips the numeric suffix from field name and includes field_type' do
        result = helper_object.render_field_for_formula_placeholder(field)
        expect(result[0]).to eq('{{test_field}}')
        expect(result[4][:field_type]).to eq('text')
      end
    end

    context 'when field name does not have numeric suffix' do
      let(:field) { double('Field', name: 'test_field_name', label: 'Test Field', field_type: 'custom_text') }

      it 'uses the field name as is and includes field_type' do
        result = helper_object.render_field_for_formula_placeholder(field)
        expect(result[0]).to eq('{{test_field_name}}')
        expect(result[4][:field_type]).to eq('text')
      end
    end

    context 'when field name is nil' do
      let(:field) { double('Field', name: nil, label: 'Test Field') }

      it 'handles nil name gracefully and includes field_type' do
        result = helper_object.render_field_for_formula_placeholder(field)
        expect(result[0]).to eq('{{}}')
        expect(result[4][:field_type]).to eq('text')
      end
    end

    context 'when is_nested is true' do
      context 'when field name starts with cf_' do
        let(:field) { double('Field', name: 'cf_05_dept_1___level_2_123', label: 'Level 2 Field', field_type: 'custom_text') }

        it 'inserts cd_ after cf_ prefix and includes field_type' do
          result = helper_object.render_field_for_formula_placeholder(field, true)
          expect(result[0]).to eq('{{cf_cd_05_dept_1___level_2}}')
          expect(result[4][:field_type]).to eq('text')
        end
      end

      context 'when field name starts with cf_ but has no numeric suffix' do
        let(:field) { double('Field', name: 'cf_nested_field_name', label: 'Nested Field', field_type: 'custom_text') }

        it 'inserts cd_ after cf_ prefix and includes field_type' do
          result = helper_object.render_field_for_formula_placeholder(field, true)
          expect(result[0]).to eq('{{cf_cd_nested_field_name}}')
          expect(result[4][:field_type]).to eq('text')
        end
      end

      context 'when field name does not start with cf_' do
        let(:field) { double('Field', name: 'other_field_123', label: 'Other Field', field_type: 'custom_text') }

        it 'does not insert cd_ prefix and includes field_type' do
          result = helper_object.render_field_for_formula_placeholder(field, true)
          expect(result[0]).to eq('{{other_field}}')
          expect(result[4][:field_type]).to eq('text')
        end
      end
    end
  end

  describe '#render_formula_ci_field' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }
    context 'when field has no name' do
      let(:field) { double('Field', name: nil) }
      it 'returns nil' do
        result = helper_object.render_formula_ci_field(field)
        expect(result).to be_nil
      end
    end

    context 'when field has a name' do
      let(:field) do
        double('Field',
          name: 'test_field_123',
          label: 'Test Field',
          dependent?: false,
          field_type: 'custom_text'
        )
      end

      it 'returns array with field placeholder, nested hash, and field_type' do
        result = helper_object.render_formula_ci_field(field)
        expect(result).to be_a(Array)
        expect(result.first).to eq('{{test_field}}')
        expect(result[1]).to eq('Test Field')
        expect(result[4][:field_type]).to eq('text')
        expect(result.last).to eq({ field_type: 'text', nested: [] })
      end
    end

    context 'when field is dependent with nested fields' do
      let(:nested_field1) do
        double('NestedField1',
          name: 'nested_field_1_123',
          label: 'Nested 1'
        )
      end

      let(:nested_field2) do
        double('NestedField2',
          name: 'nested_field_2_123',
          label: 'Nested 2'
        )
      end

      let(:field) do
        double('Field',
          name: 'parent_field_123',
          label: 'Parent Field',
          dependent?: true,
          nested_fields: [nested_field1, nested_field2]
        )
      end

      it 'includes nested field placeholders with field_type' do
        result = helper_object.render_formula_ci_field(field)
        expect(result.last[:nested].length).to eq(2)
        expect(result.last[:nested].first[0]).to eq('{{nested_field_1}}')
        expect(result.last[:nested].first[4][:field_type]).to eq('text')
        expect(result.last[:nested].last[0]).to eq('{{nested_field_2}}')
        expect(result.last[:nested].last[4][:field_type]).to eq('text')
      end
    end
  end

  describe '#custom_validation_placeholders' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }
    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }

    before do
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_return({})
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch)
        .with('custom_validation_default_placeholders')
        .and_return([
          ['{{name}}', 'Name', '', 'name'],
          ['{{description}}', 'Description', '', 'description']
        ])
    end

    context 'when item is a new record' do
      let(:new_item) { Catalog::Item.new(category_id: category.id) }

      it 'returns only default placeholders' do
        allow(new_item).to receive(:new_record?).and_return(true)
        result = helper_object.custom_validation_placeholders(new_item)
        expect(result[:placeholder][:service_item]).to include(['{{name}}', 'Name', '', 'name'])
        expect(result[:placeholder][:service_item].length).to eq(2)
      end

      it 'returns field_type_mapping as empty hash' do
        allow(new_item).to receive(:new_record?).and_return(true)
        result = helper_object.custom_validation_placeholders(new_item)
        expect(result[:field_type_mapping]).to eq({})
      end
    end

    context 'when item has custom fields' do
      let(:field1) { double('field', name: 'cf_field1_123', label: 'Field 1', dependent?: false, has_section?: false, field_type: 'custom_text') }
      let(:field2) { double('field', name: 'cf_field2_456', label: 'Field 2', dependent?: false, has_section?: false, field_type: 'custom_number') }

      before do
        allow(item).to receive(:new_record?).and_return(false)
        allow(item).to receive(:custom_validation_placeholder_eligible_fields).and_return([field1, field2])
      end

      it 'includes custom field placeholders' do
        result = helper_object.custom_validation_placeholders(item)
        expect(result[:placeholder][:service_item].length).to eq(4) # 2 default + 2 custom
        expect(result[:placeholder][:service_item]).to include(['{{cf_field1}}', 'Field 1', '', 'custom_field_cf_field1', { nested: [] }])
        expect(result[:placeholder][:service_item]).to include(['{{cf_field2}}', 'Field 2', '', 'custom_field_cf_field2', { nested: [] }])
      end

      it 'returns field_type_mapping with placeholder key without curly braces' do
        result = helper_object.custom_validation_placeholders(item)
        expect(result[:field_type_mapping]).to eq('cf_field1' => 'custom_text', 'cf_field2' => 'custom_number')
      end
    end

    context 'when item has section fields' do
      let(:sec_field) { double('sec_field', name: 'cf_sec_field_222', label: 'Section Field', field_type: 'custom_text', formula_field?: false, dependent?: false) }
      let(:section_field) { double('field', name: 'cf_section_111', label: 'Section', dependent?: false, has_section?: true, sec_fields: [sec_field], field_type: 'section') }

      before do
        allow(item).to receive(:new_record?).and_return(false)
        allow(item).to receive(:custom_validation_placeholder_eligible_fields).and_return([section_field])
      end

      it 'includes section field placeholders' do
        result = helper_object.custom_validation_placeholders(item)
        expect(result[:placeholder][:service_item]).to include(['{{cf_sec_field}}', 'Section Field', '', 'custom_field_cf_sec_field', { nested: [] }])
      end

      it 'returns field_type_mapping for the section field' do
        result = helper_object.custom_validation_placeholders(item)
        expect(result[:field_type_mapping]).to include('cf_section' => 'section')
      end

      context 'when section field has unsupported field type' do
        let(:unsupported_field) { double('unsupported_field', name: 'cf_unsupported_333', label: 'Unsupported', field_type: 'custom_attachment', formula_field?: false, dependent?: false) }
        let(:section_field) { double('field', name: 'cf_section_111', label: 'Section', dependent?: false, has_section?: true, sec_fields: [sec_field, unsupported_field], field_type: 'section') }

        it 'excludes unsupported field types from placeholders' do
          result = helper_object.custom_validation_placeholders(item)
          expect(result[:placeholder][:service_item]).to include(['{{cf_sec_field}}', 'Section Field', '', 'custom_field_cf_sec_field', { nested: [] }])
          expect(result[:placeholder][:service_item].map { |p| p[0] }).not_to include('{{cf_unsupported}}')
        end
      end

      context 'when section field is a formula field' do
        let(:formula_field) { double('formula_field', name: 'cf_formula_444', label: 'Formula', field_type: 'custom_text', formula_field?: true, dependent?: false) }
        let(:section_field) { double('field', name: 'cf_section_111', label: 'Section', dependent?: false, has_section?: true, sec_fields: [sec_field, formula_field], field_type: 'section') }

        it 'excludes formula fields from placeholders' do
          result = helper_object.custom_validation_placeholders(item)
          expect(result[:placeholder][:service_item]).to include(['{{cf_sec_field}}', 'Section Field', '', 'custom_field_cf_sec_field', { nested: [] }])
          expect(result[:placeholder][:service_item].map { |p| p[0] }).not_to include('{{cf_formula}}')
        end
      end
    end
  end

  describe '#render_custom_validation_ci_field' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    context 'when field has no name' do
      let(:field) { double('Field', name: nil) }

      it 'returns nil' do
        result = helper_object.render_custom_validation_ci_field(field)
        expect(result).to be_nil
      end
    end

    context 'when field has a name' do
      let(:field) do
        double('Field',
          name: 'test_field_123',
          label: 'Test Field',
          dependent?: false
        )
      end

      it 'returns array with field placeholder and nested hash' do
        result = helper_object.render_custom_validation_ci_field(field)
        expect(result).to be_a(Array)
        expect(result.first).to eq('{{test_field}}')
        expect(result[1]).to eq('Test Field')
        expect(result.last).to eq({ nested: [] })
      end
    end

    context 'when field is dependent with nested fields' do
      let(:nested_field1) do
        double('NestedField1',
          name: 'cf_nested_1_123',
          label: 'Nested 1'
        )
      end

      let(:nested_field2) do
        double('NestedField2',
          name: 'cf_nested_2_123',
          label: 'Nested 2'
        )
      end

      let(:field) do
        double('Field',
          name: 'cf_parent_field_123',
          label: 'Parent Field',
          dependent?: true,
          nested_fields: [nested_field1, nested_field2]
        )
      end

      it 'includes nested field placeholders' do
        result = helper_object.render_custom_validation_ci_field(field)
        expect(result.last[:nested].length).to eq(2)
        expect(result.last[:nested].first[0]).to eq('{{cf_nested_1}}')
        expect(result.last[:nested].last[0]).to eq('{{cf_nested_2}}')
      end
    end
  end

  describe '#render_field_for_custom_validation_placeholder' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    context 'when field name has numeric suffix' do
      let(:field) { double('Field', name: 'test_field_123', label: 'Test Field') }

      it 'strips the numeric suffix from field name' do
        result = helper_object.render_field_for_custom_validation_placeholder(field)
        expect(result).to eq(['{{test_field}}', 'Test Field', '', 'custom_field_test_field'])
      end
    end

    context 'when field name does not have numeric suffix' do
      let(:field) { double('Field', name: 'test_field_name', label: 'Test Field') }

      it 'uses the field name as is' do
        result = helper_object.render_field_for_custom_validation_placeholder(field)
        expect(result).to eq(['{{test_field_name}}', 'Test Field', '', 'custom_field_test_field_name'])
      end
    end

    context 'when field name is nil' do
      let(:field) { double('Field', name: nil, label: 'Test Field') }

      it 'handles nil name gracefully' do
        result = helper_object.render_field_for_custom_validation_placeholder(field)
        expect(result).to eq(['{{}}', 'Test Field', '', 'custom_field_'])
      end
    end

    context 'when field name starts with cf_ and has numeric suffix' do
      let(:field) { double('Field', name: 'cf_nested_field_456', label: 'Nested Field') }

      it 'strips numeric suffix and uses name as is' do
        result = helper_object.render_field_for_custom_validation_placeholder(field)
        expect(result).to eq(['{{cf_nested_field}}', 'Nested Field', '', 'custom_field_cf_nested_field'])
      end
    end
  end

  describe '#render_field' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    it 'includes field_type in placeholder array' do
      field = double('Field', name: 'test_field_123', label: 'Test Field', field_type: 'custom_text')
      result = helper_object.render_field(field)
      expect(result[4][:field_type]).to eq('text')
    end

    it 'handles date_time field type' do
      field = double('Field', name: 'created_at_iso', label: 'Created At ISO', field_type: 'custom_date_time')
      result = helper_object.render_field(field)
      expect(result[4][:field_type]).to eq('date_time')
    end

    it 'handles field without field_type method' do
      field = double('Field', name: 'test_field', label: 'Test Field')
      allow(field).to receive(:respond_to?).with(:field_type).and_return(false)
      result = helper_object.render_field(field)
      expect(result[4][:field_type]).to eq('text')
    end
  end

  describe '#render_ci_field' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper).extend(Itil::PlaceHoldersHelper) }
    let(:placeholders) { { custom_fields: [] } }

    before do
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
    end

    it 'merges nested values and options correctly' do
      nested_field = double('NestedField', name: 'nested_123', label: 'Nested', field_type: 'custom_text')
      custom_field = double('CustomField',
        name: 'test_field_123',
        label: 'Test Field',
        dependent?: true,
        nested_fields: [nested_field],
        field_type: 'custom_text'
      )

      helper_object.render_ci_field(custom_field, placeholders)

      result = placeholders[:custom_fields].first
      expect(result[4][:nested]).to be_an(Array)
      expect(result[4][:nested].first[4][:field_type]).to eq('text')
    end

    it 'calls set_lookup_field_options and merges options for lookup fields' do
      custom_field = double('CustomField',
        name: 'test_field_123',
        label: 'Test Field',
        dependent?: false,
        field_type: 'custom_text',
        all_lookup_field?: true,
        data_source: 1
      )
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)

      helper_object.render_ci_field(custom_field, placeholders)

      result = placeholders[:custom_fields].first
      expect(result[4][:field_type]).to eq('lookup')
      expect(result[4][:data_source]).to eq(1)
    end
  end

  describe '#user_placeholder_fields' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }
    let(:contact_form) { double('ContactForm', public_contact_fields_from_cache: []) }

    before do
      allow(Account.current).to receive(:contact_form).and_return(contact_form)
    end

    it 'includes field_type for system.queryString when api_requested_for_lookup is true' do
      allow(Account.current).to receive(:api_requested_for_lookup?).and_return(true)
      result = helper_object.user_placeholder_fields
      system_placeholder = result[:system_placeholder].first
      expect(system_placeholder[4][:field_type]).to eq('text')
    end

    it 'does not include system_placeholder when api_requested_for_lookup is false' do
      allow(Account.current).to receive(:api_requested_for_lookup?).and_return(false)
      result = helper_object.user_placeholder_fields
      expect(result[:system_placeholder]).to be_nil
    end
  end

  describe '#add_nested_placeholders_under_last_approver_name' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    it 'adds field_type paragraph for remark placeholders' do
      placeholders = {
        tickets: [
          ['{{approval.last_approver_name}}', 'Last Approver', '', 'last_approver_name', { nested: [] }]
        ]
      }
      helper_object.add_nested_placeholders_under_last_approver_name(placeholders, 0, 4, 'last_approval_remark')
      nested = placeholders[:tickets][0][4][:nested].first
      expect(nested[4][:field_type]).to eq('paragraph')
    end

    it 'adds field_type text for status placeholders' do
      placeholders = {
        tickets: [
          ['{{approval.last_approver_name}}', 'Last Approver', '', 'last_approver_name', { nested: [] }]
        ]
      }
      helper_object.add_nested_placeholders_under_last_approver_name(placeholders, 0, 4, 'last_approval_status')
      nested = placeholders[:tickets][0][4][:nested].first
      expect(nested[4][:field_type]).to eq('text')
    end
  end

  describe '#load_selected_requester_groups_data' do
    context 'when item is present' do
      let(:requester_group) { create_requester_group(@account) }
      let(:category) do
        cat = create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        # Ensure category has api_name for item creation
        cat.update_column(:api_name, "test_category_#{cat.id}") if cat.api_name.blank?
        cat.reload
      end
      let(:item) do
        # Use create_service_item which properly handles form initialization
        # but ensure category is loaded before setting applicable_to_workspace_ids
        cat = category
        # Create item without applicable_to_workspace_ids first
        item = create_service_item(cat.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
          requester_group_visibilities: {group_id: requester_group.id}
        )
        # Reload to ensure category association is available
        item.reload
        # Ensure category is loaded in memory
        item.category = cat
        # Now set applicable_to_workspace_ids after category is loaded
        item.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        item.save!
        item
      end

      context 'when include workspace is true' do
        it 'should return the selected requester groups data' do
          object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
          allow(object_with_items_helper).to receive(:current_account).and_return(@account)
          expect(object_with_items_helper.load_selected_requester_groups_data(item, true)).to be_present
        end
      end

      context 'when include workspace is false' do
        it 'should return the selected requester groups data' do
          object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
          allow(object_with_items_helper).to receive(:current_account).and_return(@account)
          expect(object_with_items_helper.load_selected_requester_groups_data(item, false)).to be_present
        end
      end

      context 'when requester group visibilities are not present' do
        let(:item) do
          cat = category
          # Create item without applicable_to_workspace_ids first
          item = create_service_item(cat.id,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          )
          # Reload to ensure category association is available
          item.reload
          # Ensure category is loaded in memory
          item.category = cat
          # Now set applicable_to_workspace_ids after category is loaded
          item.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
          item.save!
          item
        end
        it 'should return the selected requester groups data as empty array' do
          object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
          allow(object_with_items_helper).to receive(:current_account).and_return(@account)
          expect(object_with_items_helper.load_selected_requester_groups_data(item, true)).to eq([])
        end
      end

      context 'when requester group is invalid' do
        let(:item) do
          cat = category
          # Create item without applicable_to_workspace_ids first
          item = create_service_item(cat.id,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
            requester_group_visibilities: {group_id: Faker::Number.number(digits: 2)}
          )
          # Reload to ensure category association is available
          item.reload
          # Ensure category is loaded in memory
          item.category = cat
          # Now set applicable_to_workspace_ids after category is loaded
          item.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
          item.save!
          item
        end
        it 'should return the selected requester groups data as empty array' do
          object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
          allow(object_with_items_helper).to receive(:current_account).and_return(@account)
          expect(object_with_items_helper.load_selected_requester_groups_data(item, true)).to eq([])
        end
      end
    end

    context 'when item is not present' do
      it 'should return the selected requester groups data as empty array' do
        object_with_items_helper = Object.new.extend(Catalog::ItemsHelper)
        allow(object_with_items_helper).to receive(:current_account).and_return(@account)
        expect(object_with_items_helper.load_selected_requester_groups_data(nil)).to eq([])
      end
    end
  end

  describe '#lookup_placeholders_for_document_generator' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    it 'returns hash with tickets, requester, and requested_for placeholders' do
      result = helper_object.lookup_placeholders_for_document_generator

      expect(result).to have_key(:tickets)
      expect(result).to have_key(:requester)
      expect(result).to have_key(:requested_for)
      expect(result[:tickets]).to be_an(Array)
      expect(result[:requester]).to be_an(Array)
      expect(result[:requested_for]).to be_an(Array)
    end

    it 'includes field_type and data_source in placeholder options' do
      result = helper_object.lookup_placeholders_for_document_generator

      ticket_agent = result[:tickets].find { |p| p[0] == '{{ticket.agent}}' }
      expect(ticket_agent[4][:field_type]).to eq('lookup')
      expect(ticket_agent[4][:data_source]).to eq(5)
    end
  end

  describe '#determine_field_type_from_field' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    it 'returns date_time for _iso placeholder' do
      field = double('Field')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.created_at_iso}}')).to eq('date_time')
    end

    it 'returns text when field does not respond to field_type' do
      field = double('Field')
      allow(field).to receive(:respond_to?).with(:field_type).and_return(false)
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.name}}')).to eq('text')
    end

    it 'returns mapped field_type when field responds to field_type' do
      field = double('Field', field_type: 'custom_date')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.date}}')).to eq('date_time')

      field = double('Field', field_type: 'custom_integer')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.count}}')).to eq('number')

      field = double('Field', field_type: 'custom_decimal')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.amount}}')).to eq('decimal')

      field = double('Field', field_type: 'custom_rich_text')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.description}}')).to eq('paragraph')

      field = double('Field', field_type: 'custom_dropdown')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.status}}')).to eq('dropdown')
    end

    it 'returns default text type when field_type is not in CUSTOM_FIELDS_SUPPORTED' do
      field = double('Field', field_type: 'unknown_type')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.name}}')).to eq(:text)
    end

    it 'uses FIELD_TYPE_MAPPING for field type conversion' do
      field = double('Field', field_type: 'custom_date_time')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.date}}')).to eq('date_time')

      field = double('Field', field_type: 'custom_big_number')
      expect(helper_object.determine_field_type_from_field(field, '{{ticket.count}}')).to eq('number')
    end
  end

  describe '#document_generator_fields' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }
    let(:additional_info_group) { double('Group', id: 123) }

    before do
      allow(helper_object).to receive(:current_account).and_return(@account)
      allow(Account.current).to receive(:old_sandbox?).and_return(false)
      allow(Account.current).to receive(:user_additional_info_field_group).and_return(additional_info_group)
    end

    context 'when oncall_scheduling is enabled' do
      it 'includes acknowledged_by.name placeholder' do
        allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(true)
        allow(helper_object).to receive(:ticket_placeholders).and_return({
          tickets: [],
          ticket_fields: [],
          requester: { additional_info_group.id.to_s => { placeholders: [] } },
          requested_for: { additional_info_group.id.to_s => { placeholders: [] } },
          system_fields: []
        })
        allow(helper_object).to receive(:add_last_approval_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_placeholders_details).and_return(['', '', '', ''])
        allow(helper_object).to receive(:associated_asset_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_requester_placeholders).and_return(nil)
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)

        result = helper_object.document_generator_fields
        acknowledged_by = result[:tickets].find { |p| p[0] == '{{ticket.acknowledged_by.name}}' }
        expect(acknowledged_by).not_to be_nil
        expect(acknowledged_by[4][:field_type]).to eq('text')
      end
    end

    context 'when oncall_scheduling is disabled' do
      it 'does not include acknowledged_by.name placeholder' do
        allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(false)
        allow(helper_object).to receive(:ticket_placeholders).and_return({
          tickets: [],
          ticket_fields: [],
          requester: { additional_info_group.id.to_s => { placeholders: [] } },
          requested_for: { additional_info_group.id.to_s => { placeholders: [] } },
          system_fields: []
        })
        allow(helper_object).to receive(:add_last_approval_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_placeholders_details).and_return(['', '', '', ''])
        allow(helper_object).to receive(:associated_asset_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_requester_placeholders).and_return(nil)
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)

        result = helper_object.document_generator_fields
        acknowledged_by = result[:tickets].find { |p| p[0] == '{{ticket.acknowledged_by.name}}' }
        expect(acknowledged_by).to be_nil
      end
    end

    context 'when esm_doc_list_view is enabled' do
      it 'calls add_lookup_placeholders' do
        allow(helper_object).to receive(:ticket_placeholders).and_return({
          tickets: [],
          ticket_fields: [],
          requester: { additional_info_group.id.to_s => { placeholders: [] } },
          requested_for: { additional_info_group.id.to_s => { placeholders: [] } },
          system_fields: []
        })
        allow(helper_object).to receive(:add_last_approval_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_placeholders_details).and_return(['', '', '', ''])
        allow(helper_object).to receive(:associated_asset_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_requester_placeholders).and_return(nil)
        allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(false)
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)

        expect(helper_object).to receive(:add_lookup_placeholders).and_call_original
        helper_object.document_generator_fields
      end

      it 'includes field_type in all placeholders' do
        allow(helper_object).to receive(:ticket_placeholders).and_return({
          tickets: [],
          ticket_fields: [],
          requester: { additional_info_group.id.to_s => { placeholders: [] } },
          requested_for: { additional_info_group.id.to_s => { placeholders: [] } },
          system_fields: []
        })
        allow(helper_object).to receive(:add_last_approval_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_placeholders_details).and_return(['{{ticket.department_head}}', 'Dept Head', '', 'dept_head', { field_type: 'text' }])
        allow(helper_object).to receive(:associated_asset_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_requester_placeholders).and_return(nil)
        allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(false)
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)

        result = helper_object.document_generator_fields
        expect(result[:tickets].find { |p| p[0] == '{{ticket.id_numeric}}' }[4][:field_type]).to eq('number')
        expect(result[:system_fields].find { |p| p[0] == '{{current_date}}' }[4][:field_type]).to eq('date_time')
        expect(result[:system_fields].find { |p| p[0] == '{{current_date_and_time}}' }[4][:field_type]).to eq('text')
        expect(result[:ticket_fields].find { |p| p[0] == '{{ticket.created_at}}' }[4][:field_type]).to eq('date_time')
      end
    end

    context 'when esm_doc_list_view is disabled' do
      it 'does not call add_lookup_placeholders' do
        allow(helper_object).to receive(:ticket_placeholders).and_return({
          tickets: [],
          ticket_fields: [],
          requester: { additional_info_group.id.to_s => { placeholders: [] } },
          requested_for: { additional_info_group.id.to_s => { placeholders: [] } },
          system_fields: []
        })
        allow(helper_object).to receive(:add_last_approval_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_placeholders_details).and_return(['', '', '', ''])
        allow(helper_object).to receive(:associated_asset_placeholders).and_return(nil)
        allow(helper_object).to receive(:add_requester_placeholders).and_return(nil)
        allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(false)
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)

        expect(helper_object).not_to receive(:add_lookup_placeholders)
        helper_object.document_generator_fields
      end
    end
  end

  describe '#add_lookup_placeholders' do
    let(:helper_object) { Object.new.extend(Catalog::ItemsHelper) }

    context 'when hr_data_management_supported is true' do
      it 'adds lookup placeholders to nested hash structure' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: {},
          requested_for: {}
        }
        additional_info_group = double('Group', id: 123)
        allow(Account.current).to receive(:user_additional_info_field_group).and_return(additional_info_group)

        helper_object.add_lookup_placeholders(placeholders, true)

        expect(placeholders[:tickets]).not_to be_empty
        expect(placeholders[:requester][additional_info_group.id.to_s][:placeholders]).not_to be_empty
        expect(placeholders[:requested_for][additional_info_group.id.to_s][:placeholders]).not_to be_empty
      end
    end

    context 'when hr_data_management_supported is false' do
      it 'adds lookup placeholders to array structure' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: []
        }

        helper_object.add_lookup_placeholders(placeholders, false)

        expect(placeholders[:tickets]).not_to be_empty
        expect(placeholders[:requester]).not_to be_empty
        expect(placeholders[:requested_for]).not_to be_empty
      end
    end

    context 'when all_users_placeholders has tickets' do
      it 'concatenates tickets placeholders' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: []
        }
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [['{{ticket.agent}}', 'Agent', '', 'agent', { field_type: 'lookup' }]],
          requester: [],
          requested_for: []
        })

        helper_object.add_lookup_placeholders(placeholders, false)

        expect(placeholders[:tickets]).not_to be_empty
        expect(placeholders[:tickets].first[0]).to eq('{{ticket.agent}}')
      end
    end

    context 'when all_users_placeholders has ticket_fields' do
      it 'concatenates ticket_fields placeholders' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: []
        }
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [],
          ticket_fields: [['{{ticket.field}}', 'Field', '', 'field', { field_type: 'lookup' }]],
          requester: [],
          requested_for: []
        })

        helper_object.add_lookup_placeholders(placeholders, false)

        expect(placeholders[:ticket_fields]).not_to be_empty
      end
    end

    context 'when hr_data_management_supported is true' do
      it 'concatenates requester placeholders to nested structure' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: {},
          requested_for: {}
        }
        additional_info_group = double('Group', id: 123)
        allow(Account.current).to receive(:user_additional_info_field_group).and_return(additional_info_group)
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [],
          ticket_fields: [],
          requester: [['{{ticket.requester}}', 'Requester', '', 'requester', { field_type: 'lookup' }]],
          requested_for: []
        })

        helper_object.add_lookup_placeholders(placeholders, true)

        expect(placeholders[:requester][additional_info_group.id.to_s][:placeholders]).not_to be_empty
      end

      it 'concatenates requested_for placeholders to nested structure' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: {},
          requested_for: {}
        }
        additional_info_group = double('Group', id: 123)
        allow(Account.current).to receive(:user_additional_info_field_group).and_return(additional_info_group)
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: [['{{ticket.actual_requester}}', 'Requested For', '', 'requested_for', { field_type: 'lookup' }]]
        })

        helper_object.add_lookup_placeholders(placeholders, true)

        expect(placeholders[:requested_for][additional_info_group.id.to_s][:placeholders]).not_to be_empty
      end
    end

    context 'when hr_data_management_supported is false' do
      it 'concatenates requester placeholders to array' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: []
        }
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [],
          ticket_fields: [],
          requester: [['{{ticket.requester}}', 'Requester', '', 'requester', { field_type: 'lookup' }]],
          requested_for: []
        })

        helper_object.add_lookup_placeholders(placeholders, false)

        expect(placeholders[:requester]).not_to be_empty
      end

      it 'concatenates requested_for placeholders to array' do
        placeholders = {
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: []
        }
        allow(helper_object).to receive(:lookup_placeholders_for_document_generator).and_return({
          tickets: [],
          ticket_fields: [],
          requester: [],
          requested_for: [['{{ticket.actual_requester}}', 'Requested For', '', 'requested_for', { field_type: 'lookup' }]]
        })

        helper_object.add_lookup_placeholders(placeholders, false)

        expect(placeholders[:requested_for]).not_to be_empty
      end
    end
  end

  private

  def mock_additional_placeholder_generators(object_with_items_helper)
    allow(object_with_items_helper).to receive_message_chain(:current_account, :features_included?).and_return(false)
    allow(object_with_items_helper).to receive(:add_placeholders_details).and_return(['', '', '', ''])
    allow(object_with_items_helper).to receive(:associated_asset_placeholders).and_return(nil)
    allow(object_with_items_helper).to receive(:add_requester_placeholders).and_return(nil)
  end
end
