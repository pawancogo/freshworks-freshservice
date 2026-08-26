# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'

RSpec.describe InstanceManagement::InstanceConfigurationBlueprint, instance_management: true do
  describe 'views' do
    let(:instance_configuration) { FactoryBot.create(:instance_configuration) }

    describe 'associated_skeleton' do
      it 'includes the specified fields' do
        view = described_class.render_as_hash(instance_configuration, view: :associated_skeleton)

        expect(view.keys).to contain_exactly(:id, :title, :entity_api_name, :module_type, :created_by, :updated_by, :created_at, :updated_at, :workspace_id)
      end
    end

    describe 'public_index' do
      it 'includes the associated_skeleton view and additional fields' do
        view = described_class.render_as_hash(instance_configuration, view: :public_index)

        expect(view.keys).to contain_exactly(:id, :title, :entity_api_name, :module_type, :created_by, :updated_by, :created_at, :updated_at, :config_set_item_id, :selected, :workspace_id, :parent_title, :internal_url)
      end
    end

    describe 'public_show' do
      it 'includes the associated_skeleton view' do
        view = described_class.render_as_hash(instance_configuration, view: :public_show)

        expect(view.keys).to contain_exactly(:id, :title, :entity_api_name, :module_type, :created_by, :updated_by, :created_at, :updated_at, :workspace_id)
      end
    end
  end
end
