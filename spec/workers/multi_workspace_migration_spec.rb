# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MultiWorkspaceMigration, type: :worker do
  include WorkspaceHelper
  before_all do
    @primary_ws = Workspace.primary_workspace
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
  end
  before do
    @account.make_current
    allow(@account).to receive(:global_workspace_from_cache).and_return(@global_ws)
  end

  it 'migrates default policies to global workspace during multi-workspace setup' do
    MultiWorkspaceMigration.new.perform({ account_id: @account.id })
    expect(@account.sla_policies.ticket_default.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    expect(@account.ola_policies.default.first.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    expect(@account.default_business_calendar.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  describe '#migrate_obj' do
    it 'handles empty arguments without crashing' do
      # Test that the method can handle empty arguments without crashing
      expect { described_class.new.send(:migrate_obj, {}) }.not_to raise_error
    end
  end

  describe '#migrate_admin_modules' do
    let(:worker) { described_class.new }

    context 'when exception occurs during migration' do
      before do
        allow(@account).to receive(:safe_send).and_raise(StandardError.new('test error'))
      end

      it 'processes all ADMIN_MODULES even when individual safe_send calls raise exceptions' do
        described_class::ADMIN_MODULES.each do |admin_module|
          expect(@account).to receive(:safe_send).with(admin_module).and_raise(StandardError.new('test error'))
        end
        expect { worker.send(:migrate_admin_modules) }.not_to raise_error
      end
    end

    context 'when migration succeeds' do
      before do
        allow(@account).to receive(:safe_send).and_return(nil)
      end

      it 'calls migrate_to_global_workspace once per ADMIN_MODULE when safe_send succeeds' do
        described_class::ADMIN_MODULES.each do |admin_module|
          expect(@account).to receive(:safe_send).with(admin_module).and_return(double('AdminModuleItems'))
        end
        # Should call migrate_to_global_workspace for each admin module
        expect(worker).to receive(:migrate_to_global_workspace).exactly(described_class::ADMIN_MODULES.count).times

        worker.send(:migrate_admin_modules)
      end
    end
  end
end
