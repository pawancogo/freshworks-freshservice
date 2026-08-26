# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::CategoryBlueprint, type: :blueprint do
  include Catalog::ItemHelper

  describe 'config_export view' do
    let(:workspace) { Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
    let(:parent_category) do
      create_service_category
    end
    let(:child_category) do
      create_child_service_category
    end

    context 'flag off condition' do
      before do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(false)
      end

      it 'returns all expected fields' do
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response.keys.sort).to eq([
                                          :name, :description, :visibility, :position, :group_visibility,
                                          :agent_group_visibility, :ref_id, :parent_catalog_category_api_name,
                                          :hierarchy_order
                                         ].sort)
      end

      it 'doest not returns values for parent api name and hierarchy order in flag off condition' do
        child_category.parent = parent_category
        child_category.build_category_hierarchy(order: 'az')
        child_category.save!
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(nil)
        expect(response[:hierarchy_order]).to eq(nil)
      end

      it 'returns values when parent is nil and hierarchy order is not present in flag off condition' do
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(nil)
        expect(response[:hierarchy_order]).to eq(nil)
      end
    end

    context 'flag on condition' do
      before do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
      end

      it 'returns values for parent api name and hierarchy order if parent and hierarchy is present in flag on condition' do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
        child_category.parent = parent_category
        child_category.build_category_hierarchy(order: 'az')
        child_category.save!
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(parent_category.api_name)
        expect(response[:hierarchy_order]).to eq('az')
      end

      it 'returns values for parent api name and hierarchy order as nil if parent and hierarchy is not present in flag on condition' do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
        child_category = create_child_service_category
        child_category.category_hierarchy = nil
        child_category.parent = parent_category
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(parent_category.api_name)
        expect(response[:hierarchy_order]).to eq(nil)
      end

      it 'returns values when parent and hierarchy are present' do
        child_category.parent = parent_category
        child_category.build_category_hierarchy(order: 'az')
        child_category.save!

        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(parent_category.api_name)
        expect(response[:hierarchy_order]).to eq('az')
      end

      it 'returns nils when parent and hierarchy are not present' do
        child_category = create_child_service_category
        child_category.category_hierarchy = nil
        response = described_class.render_as_hash(child_category, view: :config_export)
        expect(response[:parent_catalog_category_api_name]).to eq(nil)
        expect(response[:hierarchy_order]).to eq(nil)
      end
    end
  end
end
