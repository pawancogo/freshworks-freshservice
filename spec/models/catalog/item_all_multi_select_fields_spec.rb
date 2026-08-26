# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::Item, type: :model do
  include Catalog::ItemHelper

  before_all do
    @account.make_current
    Workspace.primary_workspace&.make_current
    stub_fake_services
  end
  before(:each) do
    @account.make_current
    Workspace.primary_workspace&.make_current
  end
  after(:all) { Account.reset_current_account }

  let(:category) { create_service_category }

  describe '#all_multi_select_fields' do
    it 'returns empty when item has no multi-select fields' do
      catalog_item = create_service_item(category.id)
      catalog_item.fields = [get_field({ type: :custom_text, label: 'Text', generate_id: :true })]
      catalog_item.save!

      expect(catalog_item.all_multi_select_fields).to eq([])
    end

    it 'returns only fields where multi_select_field? is true (dropdown and multi-lookup)' do
      catalog_item = create_service_item(category.id)
      text_f = get_field({ type: :custom_text, label: 'Text', generate_id: :true })
      ms_f = get_field({ type: :custom_multi_select_dropdown, label: 'MS', generate_id: :true })
      catalog_item.fields = [text_f, ms_f]
      catalog_item.save!

      result = catalog_item.all_multi_select_fields
      expect(result.size).to eq(1)
      expect(result.first).to be_multi_select_field
    end

    it 'includes archived multi-select fields (unlike multi_select_fields)' do
      catalog_item = create_service_item(category.id)
      ms_f = get_field({ type: :custom_multi_select_dropdown, label: 'MS', generate_id: :true })
      catalog_item.fields = [ms_f]
      catalog_item.save!
      ms_field = catalog_item.fields.first
      ms_field.field_options = (ms_field.field_options || {}).merge('archived' => 'true')
      catalog_item.save!

      expect(catalog_item.multi_select_fields).to eq([])
      expect(catalog_item.all_multi_select_fields.map(&:id)).to contain_exactly(ms_field.id)
    end

    it 'returns all multi-select fields when item has multiple' do
      catalog_item = create_service_item(category.id)
      ms1 = get_field({ type: :custom_multi_select_dropdown, label: 'MS1', generate_id: :true })
      ms2 = get_field({ type: :custom_multi_select_dropdown, label: 'MS2', generate_id: :true })
      catalog_item.fields = [ms1, ms2]
      catalog_item.save!

      result = catalog_item.all_multi_select_fields
      expect(result.size).to eq(2)
      expect(result.map(&:multi_select_field?)).to all(be true)
    end
  end
end
