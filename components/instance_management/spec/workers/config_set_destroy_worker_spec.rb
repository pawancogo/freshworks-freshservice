# frozen_string_literal: true

require_relative '../spec_helper'

describe InstanceManagement::ConfigSetDestroyWorker, instance_management: true do

  let(:worker) { described_class.new }

  before_all do
    Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
  end

  it 'should destroy all the items in the config set' do
    config_set = create(:config_set_with_items, target_instance_id: @target_cloned_instance.id, status: :trashed)
    Sidekiq::Testing.inline! do
      worker.perform(config_set_id: config_set.id)
    end
    expect(InstanceManagement::ConfigSetItem.where(config_set_id: config_set.id).count).to be_zero
    expect(InstanceManagement::ConfigSet.find_by(id: config_set.id)).to be_nil
  end
end
