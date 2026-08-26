# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'

describe InstanceManagement::ConfigSetBlueprint, instance_management: true do

  describe 'views' do
    let(:cloned_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }
    let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: cloned_instance.id }) }

    before do
      allow_any_instance_of(Account).to receive(:current_instance).and_return(cloned_instance)
      allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_account).and_return(Account.current)
    end

    describe 'associated_skeleton' do
      it 'includes the specified fields and association' do
        view = described_class.render_as_hash(config_set, view: :associated_skeleton)

        expect(view.keys).to contain_exactly(:id, :name, :description, :target_account_id, :status, :created_at, :updated_at, :updated_by, :target_account_name, :target_workspace, :target_workspace_id)
      end
    end

    describe 'public_index' do
      it 'includes the associated_skeleton view' do
        view = described_class.render_as_hash(config_set, view: :public_index)

        expect(view.keys).to contain_exactly(:id, :name, :description, :target_account_id, :status, :created_at, :updated_at, :updated_by, :target_account_name, :operation_type, :target_workspace, :target_workspace_id)
      end
    end

    describe 'public_show' do
      it 'includes the associated_skeleton view' do
        view = described_class.render_as_hash(config_set, view: :public_show)

        expect(view.keys).to contain_exactly(:id, :name, :description, :target_account_id, :status, :created_at, :updated_at, :updated_by, :target_account_name, :operation_type, :target_workspace, :target_workspace_id)
      end
    end

    describe 'private_config_set_item' do
      let(:config_set_item) { FactoryBot.create(:config_set_item) }
      before { config_set.config_set_items << config_set_item }

      it 'includes the associated_skeleton view and config_set_items association' do
        view = described_class.render_as_hash(config_set, view: :private_config_set_items)

        expect(view.keys).to contain_exactly(:id, :name, :description, :target_account_id, :status, :created_at, :updated_at, :updated_by, :target_account_name, :config_set_items, :target_workspace, :target_workspace_id)
        expect(view[:config_set_items]).to be_present
        expect(view[:config_set_items]).to eq(InstanceManagement::ConfigSetItemBlueprint.render_as_hash(config_set.config_set_items, view: :private_config_set_item))
      end
    end
  end
end
