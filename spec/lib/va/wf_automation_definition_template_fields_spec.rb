# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::WfAutomationDefinition, 'attach_template_fields_to_items', type: :unit do
  include Catalog::ItemHelper
  include WorkspaceTestHelper

  let(:wf_automation_obj) { Object.new.extend(Va::WfAutomationDefinition, Itil::BusinessObject::Fields) }

  describe '#attach_template_fields_to_items' do
    let(:category) { create_service_category(nil, workspace_id: Workspace.current.display_id) }
    let(:catalog_item) { create_service_item(category.id) }
    let(:template_fields_cache) { {} }

    context 'when catalog_item is found' do
      before do
        allow(catalog_item).to receive(:has_checklist).and_return(true)
        allow(catalog_item).to receive(:template_id).and_return(nil)
        allow(Workspace.current.catalog_items).to receive(:find_by).with(id: catalog_item.id).and_return(catalog_item)
      end

      it 'sets item[:has_checklist] from catalog_item.has_checklist' do
        action = { value: [{ id: catalog_item.id }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first[:has_checklist]).to be true
      end

      it 'does not set item[:fields] when template_id is nil' do
        action = { value: [{ id: catalog_item.id }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first).not_to have_key(:fields)
      end
    end

    context 'when catalog_item is found and has a template_id' do
      let(:template_id) { 42 }
      let(:fields_payload) { [{ name: 'field1' }] }

      before do
        allow(catalog_item).to receive(:has_checklist).and_return(false)
        allow(catalog_item).to receive(:template_id).and_return(template_id)
        allow(Workspace.current.catalog_items).to receive(:find_by).with(id: catalog_item.id).and_return(catalog_item)
        allow(wf_automation_obj).to receive(:fetch_document_template_fields).with(template_id).and_return(fields_payload)
      end

      it 'sets item[:has_checklist] to the catalog_item value' do
        action = { value: [{ id: catalog_item.id }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first[:has_checklist]).to be false
      end

      it 'populates template_fields_cache and item[:fields] using template_id' do
        action = { value: [{ id: catalog_item.id }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(template_fields_cache[template_id]).to eq(fields_payload)
        expect(action[:value].first[:fields]).to eq(fields_payload)
      end

      it 'reuses cached template fields and does not call fetch again' do
        cached_payload = [{ name: 'cached' }]
        template_fields_cache[template_id] = cached_payload
        expect(wf_automation_obj).not_to receive(:fetch_document_template_fields)
        action = { value: [{ id: catalog_item.id }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first[:fields]).to eq(cached_payload)
      end
    end

    context 'when catalog_item is not found' do
      before do
        allow(Workspace.current.catalog_items).to receive(:find_by).with(id: 999_999).and_return(nil)
      end

      it 'sets item[:has_checklist] to nil via safe navigation' do
        action = { value: [{ id: 999_999 }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first[:has_checklist]).to be_nil
      end

      it 'does not fetch template fields and skips setting item[:fields]' do
        expect(wf_automation_obj).not_to receive(:fetch_document_template_fields)
        action = { value: [{ id: 999_999 }] }
        wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache)
        expect(action[:value].first).not_to have_key(:fields)
      end
    end

    context 'when action[:value] contains non-Hash elements' do
      it 'skips non-Hash items without calling find_by' do
        expect(Workspace.current.catalog_items).not_to receive(:find_by)
        action = { value: ['string_value', 123, nil] }
        expect { wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache) }.not_to raise_error
      end
    end

    context 'when action[:value] is nil' do
      it 'does not raise and does not call find_by' do
        expect(Workspace.current.catalog_items).not_to receive(:find_by)
        action = { value: nil }
        expect { wf_automation_obj.send(:attach_template_fields_to_items, action, template_fields_cache) }.not_to raise_error
      end
    end
  end
end
