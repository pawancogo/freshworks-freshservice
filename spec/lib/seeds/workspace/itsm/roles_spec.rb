# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::Roles, type: :model do
  include WorkspaceHelper

  shared_examples 'invalid template type' do |template_type|
    context "when current workspace is #{template_type} workspace" do
      let!(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[template_type]) }

      it 'does not seed roles' do
        expect(RoleCreateService).not_to receive(:new)
        expect(RoleUpdateService).not_to receive(:new)
        described_class.call
      end
    end
  end

  include_examples 'invalid template type', :it
  include_examples 'invalid template type', :all_purpose
  include_examples 'invalid template type', :blank_template

  context 'when current workspace is hr workspace' do
    let!(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:hr]) }

    context 'when current workspace is cloned workspace' do
      before do
        allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      end

      it 'does not seed roles' do
        expect(RoleCreateService).not_to receive(:new)
        expect(RoleUpdateService).not_to receive(:new)
        described_class.call
      end
    end

    context 'when current workspace is not cloned workspace' do
      it 'seeds roles' do
        expect(RoleCreateService).to receive(:new).at_least(:once).and_call_original
        allow_any_instance_of(RoleCreateService).to receive(:call)
        described_class.call
      end
    end
  end

  context 'when current workspace is finance workspace' do
    let!(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:finance]) }

    it 'seeds roles' do
      expect(RoleCreateService).to receive(:new).at_least(:once).and_call_original
      allow_any_instance_of(RoleCreateService).to receive(:call)
      described_class.call
    end
  end
end
