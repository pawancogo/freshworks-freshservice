# frozen_string_literal: true

require 'rspec'
require 'rails_helper'

RSpec.describe '::WorkspaceConcerns::DefaultWorkspaceGenerator', type: :model do
  include WorkspaceTestHelper
  let(:workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, seed_template_data: false) }
  let(:model) { Cmdb::Location.new }

  context 'when workspace_id is already set' do
    before do
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      model.name = Faker::Name.unique.name
      model.workspace_id = workspace.display_id
      model.valid?
    end

    it 'does not change workspace_id' do
      expect(model.workspace_id).to eq(workspace.display_id)
    end
  end

  context 'when model does not have workspace_id attribute' do
    before do
      allow(model).to receive(:has_attribute?).with(:workspace_id).and_return(false)
    end

    it 'does not set workspace_id' do
      model.workspace_id = nil
      model.valid?
      expect(model.workspace_id).to be_nil
    end
  end
end
