# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'

describe InstanceManagement::ClonedInstanceBlueprint, instance_management: true do

  describe 'JSON field verification' do
    let(:cloned_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }

    before do
      allow_any_instance_of(Account).to receive(:current_instance).and_return(cloned_instance)
    end

    it 'should render associated_skeleton view' do
      expected_keys = %i[id name description clone_type status source_account_id last_sync_at created_at created_by cloned_account updated_at deletion_scheduled_at]
      account_expected_keys = %i[id full_domain]
      cloned_instance_json = described_class.render_as_hash(cloned_instance, view: :associated_skeleton)
      expect(cloned_instance_json.keys).to match_array(expected_keys)
      expect(cloned_instance_json[:cloned_account]).to be_a(Hash)
      expect(cloned_instance_json[:cloned_account].keys).to match_array(account_expected_keys)
    end

    it 'should render public_index view' do
      expected_keys = %i[id name description clone_type status source_account_id last_sync_at created_at created_by cloned_account updated_at deletion_scheduled_at]
      cloned_instances = InstanceManagement::ClonedInstance.where.not(status: :trashed)
      cloned_instance_json = described_class.render_as_hash(cloned_instances, view: :public_index)
      expect(cloned_instance_json).to be_a(Array)
      expect(cloned_instance_json.last.keys).to match_array(expected_keys)
      expect(cloned_instance_json.last[:cloned_account]).to be_a(Hash)
    end

    it 'should render public_show view' do
      expected_keys = %i[id name description clone_type status source_account_id last_sync_at created_at created_by cloned_account updated_at deletion_scheduled_at]
      account_expected_keys = %i[id full_domain]
      cloned_instance_json = described_class.render_as_hash(cloned_instance, view: :public_show)
      expect(cloned_instance_json.keys).to match_array(expected_keys)
      expect(cloned_instance_json[:cloned_account]).to be_a(Hash)
      expect(cloned_instance_json[:cloned_account].keys).to match_array(account_expected_keys)
    end
  end
end
