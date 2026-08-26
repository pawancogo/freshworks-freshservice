# frozen_string_literal: true

shared_examples 'global_scope' do |mod|
  before { setup_data(mod) }

  context 'with valid workspace obj in params' do
    it "fetches objects with account scope, for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: test_workspace)
      expect(obj.call.count).to eql(Account.current.public_send(mod).count)
    end
  end

  context 'with workpace obj being nil in params' do
    it "fetches objects specific to the workspace for mod: #{mod}" do
      obj = described_class.new(mod: mod, workspace: nil)
      expect(obj.call.count).to eql(Account.current.public_send(mod).count)
    end
  end
end
