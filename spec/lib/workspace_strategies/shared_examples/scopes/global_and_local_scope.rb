# frozen_string_literal: true

shared_examples 'global_and_local_scope' do |mod|
  before { setup_data(mod) }

  context 'with valid workpace obj in params' do
    context 'when include_global is true' do
      it "fetches objects specific to the workspace and global workspace, for mod: #{mod}" do
        obj = described_class.new(mod: mod, workspace: test_workspace)
        expected_count = Account.current.public_send(mod).where(workspace_id: test_workspace.workspace_condition).count
        expect(obj.call.count).to eql(expected_count)
      end
    end

    context 'when include_global is false' do
      it "fetches objects specific to the workspace, for mod: #{mod}" do
        obj = described_class.new(mod: mod, workspace: test_workspace, include_global: false)
        expected_count = test_workspace.public_send(mod).count
        expect(obj.call.count).to eql(expected_count)
      end
    end
  end

  context 'with global workpace obj in params' do
    it "fetches objects specific to the global workspace, for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: Account.current.global_workspace_from_cache)
      expect(obj.call.count).to eql(Account.current.global_workspace_from_cache.public_send(mod).count)
    end
  end

  context 'with workpace obj being nil in params' do
    it "fetches objects with account scope, for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: nil)
      expect(obj.call.count).to eql(Account.current.public_send(mod).count)
    end
  end
end
