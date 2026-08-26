# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/privileges"

RSpec.describe IntelligentAssignment::Privileges, type: :unit do
  let(:user) { double('User') }
  let(:account) { double('Account', id: 123) }
  let(:workspace) { double('Workspace', display_id: 456) }

  before do
    stub_const('Account', class_double('Account'))
    stub_const('Workspace', class_double('Workspace')) unless defined?(Workspace)
    stub_const('IntelligentAssignment::Engine', class_double('Engine'))
    allow(Account).to receive(:current).and_return(account)
  end

  describe '.for' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        manage_account: 0,
        edit_ticket_properties: 1
      })
    end

    it 'automatically sets workspace_id when options is empty and Workspace.current is available' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:system_user?).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user, options: {})
      expect(result).to eq('1')
    end

    it 'does not set workspace_id when options is not empty' do
      allow(user).to receive(:system_user?).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: 123 }).and_return(true)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: { workspace_id: 123 }).and_return(false)

      result = described_class.for(user, options: { workspace_id: 123 })
      expect(result).to eq('1')
    end

    it 'does not set workspace_id when Workspace.current is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(user).to receive(:system_user?).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: {}).and_return(true)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: {}).and_return(false)

      result = described_class.for(user, options: {})
      expect(result).to eq('1')
    end

    it 'returns 0 when user has no privileges' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:system_user?).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: 456 }).and_return(false)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user)
      expect(result).to eq('0')
    end

    it 'returns all privileges when user is system user' do
      allow(user).to receive(:system_user?).and_return(true)

      result = described_class.for(user)
      # With 2 privileges (manage_account: 0, edit_ticket_properties: 1), all_privileges = 2^2 - 1 = 3
      expect(result).to eq('3')
    end
  end

  describe '.all_privileges' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        manage_account: 0,
        edit_ticket_properties: 1,
        manage_tickets: 2
      })
    end

    it 'returns encoded value with all privileges enabled' do
      # With 3 privileges, all_privileges = 2^3 - 1 = 7
      result = described_class.all_privileges
      expect(result).to eq('7')
    end

    it 'returns correct value for different privilege counts' do
      allow(described_class).to receive(:privileges).and_return({
        manage_account: 0,
        edit_ticket_properties: 1
      })
      # With 2 privileges, all_privileges = 2^2 - 1 = 3
      result = described_class.all_privileges
      expect(result).to eq('3')
    end
  end

  describe '.compute_encoded_privilege_value' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        manage_account: 0,
        edit_ticket_properties: 1
      })
    end

    it 'computes bitmap when user has both privileges' do
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: {}).and_return(true)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: {}).and_return(true)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('3') # 2^0 + 2^1 = 1 + 2 = 3
    end

    it 'returns 0 when user has no privileges' do
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: {}).and_return(false)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: {}).and_return(false)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('0')
    end
  end

  describe 'YAML file loading' do
    it 'loads privileges from YAML file' do
      # Stub the Engine.root.join to return a path and YAML.load_file to return test data
      allow(IntelligentAssignment::Engine).to receive(:root).and_return(double('root'))
      allow(IntelligentAssignment::Engine.root).to receive(:join).with('config', 'privileges.yml').and_return('/test/path/privileges.yml')
      allow(YAML).to receive(:load_file).with('/test/path/privileges.yml').and_return({
        manage_account: 0,
        edit_ticket_properties: 1
      })

      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:system_user?).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:edit_ticket_properties, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user)
      expect(result).to eq('1')
    end
  end
end
