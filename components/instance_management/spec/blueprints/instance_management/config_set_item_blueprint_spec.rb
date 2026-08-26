# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'

RSpec.describe InstanceManagement::ConfigSetItemBlueprint, instance_management: true do
  describe 'views' do
    let(:config_set_item) { FactoryBot.create(:config_set_item) }

    describe 'associated_skeleton' do
      it 'includes the specified fields' do
        view = described_class.render_as_hash(config_set_item, view: :associated_skeleton)

        expect(view.keys).to contain_exactly(:id, :config_set_id, :title, :entity_id, :entity_type, :module_type, :entity_api_name, :action_type, :dependency, :workspace_id, :created_at, :updated_at )
      end
    end

    describe 'public_index' do
      it 'includes the associated_skeleton view and additional fields' do
        view = described_class.render_as_hash(config_set_item, view: :public_index)

        expect(view.keys).to contain_exactly(:id, :config_set_id, :title, :entity_id, :entity_type, :module_type, :entity_api_name, :action_type, :dependency, :workspace_id, :created_by, :updated_by, :created_at, :updated_at)
      end
    end

    describe 'public_show' do
      it 'includes the associated_skeleton view and specific fields' do
        view = described_class.render_as_hash(config_set_item, view: :public_show)

        expect(view.keys).to contain_exactly(:id, :config_set_id, :title, :entity_id, :entity_type, :module_type, :entity_api_name, :action_type, :dependency, :created_at, :updated_at, :workspace_id)
      end
    end

    describe 'private_config_set_item' do
      it 'includes the associated_skeleton view' do
        view = described_class.render_as_hash(config_set_item, view: :private_config_set_item)

        expect(view.keys).to contain_exactly(:id, :config_set_id, :title, :entity_id, :entity_type, :module_type, :entity_api_name, :action_type, :dependency, :workspace_id, :created_at, :updated_at)
      end
    end
  end
end
