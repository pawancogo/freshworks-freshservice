# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::AssignmentPolicies, type: :model do
  include WorkspaceHelper

  let(:seeder) { described_class.new }

  before(:each) do
    allow(IntelligentAssignment::Policy).to receive(:seed)
  end

  shared_examples 'does not seed assignment policies for cloned workspace' do |template_type|
    let(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[template_type]) }

    before(:each) do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      Current.workspace_creation_seeding = { template_type: template_type }
      allow(seeder).to receive(:current_workspace).and_return(workspace)
      allow(seeder).to receive(:current_account).and_return(Account.current)
    end

    after(:each) do
      Current.workspace_creation_seeding = nil
    end

    it 'does not call seed' do
      allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      seeder.seed
      expect(IntelligentAssignment::Policy).not_to have_received(:seed)
    end
  end

  shared_examples 'does not seed assignment policies if route_iq is not enabled' do |template_type|
    let(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[template_type]) }

    before(:each) do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
      Current.workspace_creation_seeding = { template_type: template_type }
      allow(seeder).to receive(:current_workspace).and_return(workspace)
      allow(seeder).to receive(:current_account).and_return(Account.current)
    end

    after(:each) do
      Current.workspace_creation_seeding = nil
    end

    it 'does not call seed' do
      allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      seeder.seed
      expect(IntelligentAssignment::Policy).not_to have_received(:seed)
    end
  end

  shared_examples 'seeds a single default policy' do |template_type|
    let!(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[template_type]) }

    before(:each) do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      Current.workspace_creation_seeding = { template_type: template_type }
      allow(seeder).to receive(:current_workspace).and_return(workspace)
      allow(seeder).to receive(:current_account).and_return(Account.current)
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
    end

    after(:each) do
      Current.workspace_creation_seeding = nil
    end

    it "seeds policy for #{template_type} workspace" do
      seeder.seed
      expect(IntelligentAssignment::Policy).to have_received(:seed).with(:account_id, :name, :workspace_id)
    end
  end

  include_examples 'does not seed assignment policies for cloned workspace', :hr
  include_examples 'does not seed assignment policies for cloned workspace', :finance
  include_examples 'does not seed assignment policies for cloned workspace', :legal

  include_examples 'does not seed assignment policies if route_iq is not enabled', :hr
  include_examples 'does not seed assignment policies if route_iq is not enabled', :finance
  include_examples 'does not seed assignment policies if route_iq is not enabled', :legal

  include_examples 'seeds a single default policy', :hr, 'Default Assignment Policy for Case', TicketConstants::CASE
  include_examples 'seeds a single default policy', :finance, 'Default Assignment Policy for Finance', TicketConstants::REQUEST
  include_examples 'seeds a single default policy', :legal, 'Default Assignment Policy for Legal', TicketConstants::REQUEST

  context 'when current workspace is IT workspace' do
    let(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

    before(:each) do
      Current.workspace_creation_seeding = { template_type: :it }
      allow(seeder).to receive(:current_workspace).and_return(workspace)
      allow(seeder).to receive(:current_account).and_return(Account.current)
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
    end

    after(:each) do
      Current.workspace_creation_seeding = nil
    end

    it 'seeds multiple default IT policies' do
      seeder.seed
      expect(IntelligentAssignment::Policy).to have_received(:seed).exactly(3).times
    end
  end
end
