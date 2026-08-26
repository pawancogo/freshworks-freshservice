# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::AgentExport do
  let(:entry) do
    {
     content: {
      type: :data_export,
      changes: {
       columns: [
        { is_default: true, label: "First Name", name: "first_name" },
        { is_default: false, label: "Custom Field", name: "cf_custom_field" }
       ],
       filters: [
        { all_agents: false }
       ],
       format: 'csv'
      }
     }
    }
  end

  let(:options) { {} }
  let(:agent_export_transformer) { described_class.new(entry, options) }

  before { @agent.make_current }
  describe '#translated_column_labels' do
    it 'returns column labels' do
      allow(agent_export_transformer).to receive(:current_account).and_return(Account.current)
      result = agent_export_transformer.translated_column_labels
      expect(result).to eq(["First Name", "Custom Field"])
    end
  end

  describe '#source' do
    it 'return source of transformer class as agent' do
      result = agent_export_transformer.source
      expect(result).to eq('agent')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return filter in humanized format' do
      result = agent_export_transformer.humanized_filter_changes
      expect(result.first).to eq('<strong>Filter agents by:</strong> Active Agents')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return filter in humanized format for all agent' do
      entry[:content][:changes][:filters] = [{ all_agents: true }]
      all_agent_export_transformer = described_class.new(entry, options)
      result = all_agent_export_transformer.humanized_filter_changes
      expect(result.first).to eq('<strong>Filter agents by:</strong> All Agents')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return nil when filter is blank' do
      entry[:content][:changes][:filters] = []
      all_agent_export_transformer = described_class.new(entry, options)
      result = all_agent_export_transformer.humanized_filter_changes
      expect(result).to eq(nil)
    end
  end

  describe '#humanize_data_export_create_changes' do
    it 'aggregates the humanized changes from the base class and adds view and filter changes' do
      allow(agent_export_transformer).to receive(:current_account).and_return(Account.current)
      result = agent_export_transformer.humanize_data_export_create_changes
      expect(result).to eq([["Requested agent export"], ["<strong>Exported format:</strong> CSV"], ["<strong>Exported columns:</strong> First Name, Custom Field"], ["<strong>Filter agents by:</strong> Active Agents"]])
    end
  end

  describe '#humanize_data_export_create_changes' do
    it 'aggregates the humanized changes from the base class and adds view and filter changes' do
      allow(Account.current).to receive(:old_sandbox?).and_return(false)
      result = agent_export_transformer.humanize_data_export_create_changes
      expect(result).to eq([["Requested agent export"], ["<strong>Exported format:</strong> CSV"], ["<strong>Exported columns:</strong> First Name, Custom Field"], ["<strong>Filter agents by:</strong> Active Agents"]])
    end
  end

  describe '#humanize_data_export_create_changes' do
    it 'aggregates the humanized changes from the base class and adds view and filter changes' do
      allow(Account.current).to receive(:old_sandbox?).and_return(false)
      allow(::Current).to receive(:original_user).and_return(true)
      result = agent_export_transformer.humanize_data_export_create_changes
      expect(result).to eq([["Requested agent export"], ["<strong>Exported format:</strong> CSV"], ["<strong>Exported columns:</strong> First Name, Custom Field"], ["<strong>Filter agents by:</strong> Active Agents"]])
    end
  end

  describe 'return current_account and current_user' do
    before do
      @account.make_current
      user = add_test_agent(Account.current)
      @user = user.make_current
    end
    it 'current_account' do
      expect(agent_export_transformer.current_account).to eq(@account)
    end

    it 'current_user' do
      expect(agent_export_transformer.current_user).to eq(@user)
    end
  end
end
