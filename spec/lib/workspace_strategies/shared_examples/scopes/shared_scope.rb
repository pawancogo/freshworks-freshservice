# frozen_string_literal: true

shared_examples 'shared_scope' do |mod|
  before { setup_shared_configs_data(mod) }

  context 'with valid workpace obj in params' do
    it "fetches objects with workspace_shared_settings, for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: test_workspace)
      result = obj.call
      shared_ws_ids = result.last.workspace_shared_settings.collect(&:workspace_id)
      expect(result.count).to eql(Account.current.public_send(mod).count)
      expect(shared_ws_ids).to eql([test_workspace.display_id, another_workspace.display_id])
    end
  end

  context 'with workpace obj being nil in params' do
    it "fetches objects with workspace_shared_settings, for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: nil)
      expect(obj.call.count).to eql(Account.current.public_send(mod).count)
    end
  end
end
