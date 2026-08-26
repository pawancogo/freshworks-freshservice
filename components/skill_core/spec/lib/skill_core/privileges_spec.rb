# frozen_string_literal: true

require "#{ROOT}/components/skill_core/lib/skill_core/privileges"

RSpec.describe SkillCore::Privileges, type: :serviceobject do
  let(:user) { double('User') }
  let(:account) { double('Account', id: 123) }
  let(:workspace) { double('Workspace', display_id: 456) }

  before do
    stub_const('Account', class_double('Account'))
    stub_const('Workspace', class_double('Workspace'))
    stub_const('SkillCore::Engine', class_double('Engine'))
    allow(Account).to receive(:current).and_return(account)
  end

  describe '.for' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        view_agents: 3,
        manage_agent_skills: 4
      })
    end

    it 'automatically sets workspace_id when options is empty and Workspace.current is available' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user, options: {})
      expect(result).to eq('8') # 2^3 = 8
    end

    it 'does not set workspace_id when options is not empty' do
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 123 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 123 }).and_return(false)

      result = described_class.for(user, options: { workspace_id: 123 })
      expect(result).to eq('8') # 2^3 = 8
    end

    it 'does not set workspace_id when Workspace.current is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(false)

      result = described_class.for(user, options: {})
      expect(result).to eq('8') # 2^3 = 8
    end

    it 'returns 0 when user has no privileges' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user)
      expect(result).to eq('0')
    end

    it 'returns correct value when user has manage_agent_skills privilege only' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(true)

      result = described_class.for(user)
      expect(result).to eq('16') # 2^4 = 16
    end

    it 'returns correct value when user has both privileges' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(true)

      result = described_class.for(user)
      expect(result).to eq('24') # 2^3 + 2^4 = 8 + 16 = 24
    end
  end

  describe '.compute_encoded_privilege_value' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        view_agents: 3,
        manage_agent_skills: 4
      })
    end

    it 'computes bitmap when user has both privileges' do
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(true)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('24') # 2^3 + 2^4 = 8 + 16 = 24
    end

    it 'computes bitmap when user has only view_agents privilege' do
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(false)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('8') # 2^3 = 8
    end

    it 'computes bitmap when user has only manage_agent_skills privilege' do
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(true)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('16') # 2^4 = 16
    end

    it 'returns 0 when user has no privileges' do
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(false)

      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('0')
    end

    it 'passes custom options to privilege checks' do
      custom_options = { workspace_id: 789, some_option: 'test' }
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: custom_options).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: custom_options).and_return(false)

      result = described_class.compute_encoded_privilege_value(user, options: custom_options)
      expect(result).to eq('8') # 2^3 = 8
    end
  end

  describe 'YAML file loading' do
    it 'loads privileges from YAML file' do
      # Stub the Engine.root.join to return a path and YAML.load_file to return test data
      allow(SkillCore::Engine).to receive(:root).and_return(double('root'))
      allow(SkillCore::Engine.root).to receive(:join).with('config', 'privileges.yml').and_return('/test/path/privileges.yml')
      allow(YAML).to receive(:load_file).with('/test/path/privileges.yml').and_return({
        view_agents: 3,
        manage_agent_skills: 4
      })

      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(false)

      result = described_class.for(user)
      expect(result).to eq('8') # 2^3 = 8
    end

    it 'caches privileges after loading' do
      # Reset the class variable to test caching
      described_class.class_variable_set(:@@privileges, nil) if described_class.class_variable_defined?(:@@privileges)
      allow(SkillCore::Engine).to receive(:root).and_return(double('root'))
      allow(SkillCore::Engine.root).to receive(:join).with('config', 'privileges.yml').and_return('/test/path/privileges.yml')
      expect(YAML).to receive(:load_file).with('/test/path/privileges.yml').once.and_return({
        view_agents: 3,
        manage_agent_skills: 4
      })

      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 456 }).and_return(false)

      # Call twice to test caching
      described_class.for(user)
      described_class.for(user)
    end
  end

  describe 'edge cases' do
    before do
      allow(described_class).to receive(:privileges).and_return({
        view_agents: 3,
        manage_agent_skills: 4
      })
    end

    it 'handles empty privileges hash' do
      allow(described_class).to receive(:privileges).and_return({})
      result = described_class.compute_encoded_privilege_value(user)
      expect(result).to eq('0')
    end

    it 'handles string keys in options' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(user).to receive(:privilege?).with(:view_agents, nil, options: { 'workspace_id' => 456 }).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { 'workspace_id' => 456 }).and_return(false)

      result = described_class.for(user, options: { 'workspace_id' => 456 })
      expect(result).to eq('8') # 2^3 = 8
    end
  end
end
