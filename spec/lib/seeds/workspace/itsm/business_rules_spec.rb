# frozen_string_literal: true

RSpec.describe Seeds::Workspace::Itsm::BusinessRules, type: :model do
  let(:account) { @account }
  let(:workspace) { Account.current.workspaces.create!(name: 'Workspace', state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]) }
  let(:seeder) { described_class.new }

  before do
    allow(seeder).to receive(:current_workspace).and_return(workspace)
    allow(seeder).to receive(:current_account).and_return(account)
    stub_const('Workspace::PRIMARY_WORKSPACE_DISPLAY_ID', 123)
    allow_any_instance_of(Current).to receive(:workspace_creation_seeding).and_return({
                                                                        workspace_id: workspace.id,
                                                                        template_type: 'non_it'
                                                                      })
  end

  context 'when workspace is cloned' do
    before { allow(workspace).to receive(:cloned_workspace?).and_return(true) }

    it 'does not seed any business rules' do
      expect { seeder.seed }.not_to change(BusinessRule, :count)
    end
  end

  context 'when br_system_action_enabled? is false' do
    before do
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
      allow(account).to receive(:br_system_action_enabled?).and_return(false)
    end

    it 'does not seed any business rules' do
      expect { seeder.seed }.not_to change(BusinessRule, :count)
    end
  end

  context 'when template_type is not :it' do
    before do
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
      allow(account).to receive(:br_system_action_enabled?).and_return(true)
      allow(account).to receive(:service_catalog_enabled?).and_return(false)
      allow(Current).to receive(:workspace_creation_seeding).and_return({
                                                                          workspace_id: workspace.id,
                                                                          template_type: 'non_it'
                                                                        })
    end

    it 'seeds non-it business rule' do
      BusinessRule.delete_all
      expect { seeder.seed }.to change(BusinessRule, :count).by(1)
      rule = BusinessRule.last
      expect(rule.name).to eq('Hide Impact and Urgency from Ticket Form')
      expect(rule.workspace_id).to eq(workspace.id)
    end
  end

  context 'when workspace_id is PRIMARY_WORKSPACE_DISPLAY_ID' do
    before do
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
      allow(account).to receive(:br_system_action_enabled?).and_return(true)
      allow(account).to receive(:service_catalog_enabled?).and_return(false)
      allow(Current).to receive(:workspace_creation_seeding).and_return({
                                                                          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
                                                                          template_type: 'it'
                                                                        })
    end

    it 'seeds primary workspace business rule' do
      expect { seeder.seed }.to change(BusinessRule, :count).by(1)
      rule = BusinessRule.last
      expect(rule.name).to eq('Mandate resolution note on resolving tickets')
      expect(rule.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(rule.state).to eq(BusinessRules::Constants::STATE[:active])
    end
  end

  context 'when service_catalog_enabled? is true' do
    before do
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
      allow(account).to receive(:br_system_action_enabled?).and_return(true)
      allow(account).to receive(:service_catalog_enabled?).and_return(true)
      allow(Current).to receive(:workspace_creation_seeding).and_return({
                                                                          workspace_id: workspace.id,
                                                                          template_type: 'it'
                                                                        })
      allow(I18n).to receive(:t).with('admin.business_rules.system_approval_status_rule').and_return('System Approval Status Rule')
    end

    it 'seeds service catalog business rule' do
      expect { seeder.seed }.to change(BusinessRule, :count).by(1)
      rule = BusinessRule.last
      expect(rule.name).to eq('System Approval Status Rule')
      expect(rule.workspace_id).to eq(workspace.id)
      expect(rule.state).to eq(BusinessRules::Constants::STATE[:inactive])
    end
  end

  context 'when all conditions are met and all rules should be seeded' do
    before do
      allow(workspace).to receive(:cloned_workspace?).and_return(false)
      allow(account).to receive(:br_system_action_enabled?).and_return(true)
      allow(account).to receive(:service_catalog_enabled?).and_return(true)
      allow(Current).to receive(:workspace_creation_seeding).and_return({
                                                                          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
                                                                          template_type: 'non_it'
                                                                        })
      allow(I18n).to receive(:t).with('admin.business_rules.system_approval_status_rule').and_return('System Approval Status Rule')
    end

    it 'seeds all business rules' do
      expect { seeder.seed }.to change(BusinessRule, :count).by(3)
      names = BusinessRule.last(3).map(&:name)
      expect(names).to include('Hide Impact and Urgency from Ticket Form')
      expect(names).to include('Mandate resolution note on resolving tickets')
      expect(names).to include('System Approval Status Rule')
    end
  end
end
