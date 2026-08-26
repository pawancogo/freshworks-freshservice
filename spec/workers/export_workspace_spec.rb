# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ExportWorkspace, type: :worker do
  let(:user) { add_test_agent(@account) }
  let(:args) { { user: user.id, csv_hash: { name: 'Workspace Name' }, data_hash: {}, portal_url: 'http://example.com' } }
  let(:workspace_export_instance) { instance_double(::Export::Workspace) }

  before do
    allow(Account).to receive(:current).and_return(@account)
    allow(@account.users).to receive(:find).with(user.id).and_return(user)
    allow(user).to receive(:make_current)
    allow(::Export::Workspace).to receive(:new).with(args, 'workspace').and_return(workspace_export_instance)
    allow(workspace_export_instance).to receive(:export_data)
  end

  describe '#perform' do
    it 'sets the user as current and performs the export' do
      expect(user).to receive(:make_current)
      expect(::Export::Workspace).to receive(:new).with(args, 'workspace')
      expect(workspace_export_instance).to receive(:export_data)

      described_class.new.perform(args)
    end

    it 'sets the I18n locale to the user language if available' do
      allow(I18n).to receive(:locale=)
      described_class.new.perform(args)
    end

    it 'sets the I18n locale to the account language if user language is not available' do
      allow(user).to receive(:language).and_return(nil)
      allow(I18n).to receive(:locale=)
      described_class.new.perform(args)
    end

    it 'resets the I18n locale to the default locale after execution' do
      allow(I18n).to receive(:locale=)
      described_class.new.perform(args)
    end
  end
end
