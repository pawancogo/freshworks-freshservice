# frozen_string_literal: true
require 'spec_helper'
RSpec.describe CategoryFolderPortalVisibilityWorker, type: :worker do
  describe 'sidekiq_options' do
    it 'uses solution_workspace_update queue and retries' do
      opts = described_class.get_sidekiq_options
      expect(opts['queue']).to eq(:solution_workspace_update); expect(opts['retry']).to eq(3)
    end
  end
  describe '#perform' do
    let(:worker) { described_class.new }
    it 'returns without migrating when Account.current is blank after set_current_user' do
      allow(Account).to receive(:current).and_return(nil)
      expect(worker).not_to receive(:migrate_solution_folder_portals_from_category_mapping!); worker.perform({ account_id: 1 })
    end
    it 'delegates to migrate when account is present' do
      account = instance_double(Account)
      allow(Account).to receive(:current).and_return(account)
      expect(worker).to receive(:migrate_solution_folder_portals_from_category_mapping!).with(account); worker.perform({ account_id: 1 })
    end
    it 'logs and re-raises when migration raises' do
      account = instance_double(Account, id: 9, blank?: false)
      allow(Account).to receive(:current).and_return(account)
      allow(worker).to receive(:migrate_solution_folder_portals_from_category_mapping!).and_raise(StandardError.new('boom'))
      expect(Rails.logger).to receive(:error).with(/CategoryFolderPortalVisibilityWorker failed for account_id=9/); expect { worker.perform({ account_id: 9 }) }.to raise_error(StandardError, 'boom')
    end
    it 'logs without backtrace when migration raises and backtrace is nil' do
      account = instance_double(Account, id: 9, blank?: false)
      allow(Account).to receive(:current).and_return(account)
      err = StandardError.new('boom'); allow(err).to receive(:backtrace).and_return(nil)
      allow(worker).to receive(:migrate_solution_folder_portals_from_category_mapping!).and_raise(err)
      expect(Rails.logger).to receive(:error) { |msg| expect(msg.gsub(/\e\[[0-9;]*m/, '').sub(/\A\+/, '')).to eq("CategoryFolderPortalVisibilityWorker failed for account_id=9: StandardError: boom\n") }
      expect { worker.perform({ account_id: 9 }) }.to raise_error(StandardError, 'boom')
    end
  end
  describe '#migrate_solution_folder_portals_from_category_mapping! (via send)' do
    let(:worker) { described_class.new }
    let(:account) { instance_double(Account, id: 1, portals: portals, solution_categories: categories) }
    let(:portals) { double('portals') }
    let(:categories) { double('solution_categories') }
    before do
      allow(portals).to receive(:ids).and_return([10, 20]); allow(categories).to receive(:find_each).and_yield(category)
    end
    context 'when category has no portal mapping' do
      let(:category) { instance_double(Solution::Category, portal_ids: [], folders: folders, account: account) }
      let(:folders) { double('folders') }
      let(:roots) { double('roots') }
      let(:folder) { instance_double(Solution::Folder) }
      before do
        allow(folders).to receive(:roots).and_return(roots); allow(roots).to receive(:find_each).and_yield(folder)
        allow(folder).to receive(:portal_access_mode=); allow(folder).to receive(:save!).with(validate: false)
        main = instance_double(Portal, id: 99); allow(account).to receive(:main_portal).and_return(main)
        allow(category).to receive(:portal_ids=); allow(category).to receive(:save!).with(validate: false)
      end
      it 'sets folder to specific without validation and maps default portal on category' do
        expect(folder).to receive(:portal_access_mode=).with(:specific); expect(folder).to receive(:save!).with(validate: false)
        expect(category).to receive(:portal_ids=).with([99]); expect(category).to receive(:save!).with(validate: false)
        worker.send(:migrate_solution_folder_portals_from_category_mapping!, account)
      end
    end
    context 'when category maps all portals' do
      let(:category) { instance_double(Solution::Category, portal_ids: [10, 20], folders: folders, account: account) }
      let(:folders) { double('folders') }
      let(:roots) { double('roots') }
      let(:folder) { instance_double(Solution::Folder) }
      before do
        allow(folders).to receive(:roots).and_return(roots); allow(roots).to receive(:find_each).and_yield(folder)
        allow(folder).to receive(:portal_access_mode=); allow(folder).to receive(:save!)
      end
      it 'sets folder portal_access_mode to all and saves' do
        expect(folder).to receive(:portal_access_mode=).with(:all); expect(folder).to receive(:save!)
        expect(category).not_to receive(:portal_ids=); worker.send(:migrate_solution_folder_portals_from_category_mapping!, account)
      end
    end
    context 'when category maps a strict subset of portals' do
      let(:category) { instance_double(Solution::Category, portal_ids: [10], folders: folders, account: account) }
      let(:folders) { double('folders') }
      let(:roots) { double('roots') }
      let(:folder) { instance_double(Solution::Folder) }
      before do
        allow(folders).to receive(:roots).and_return(roots); allow(roots).to receive(:find_each).and_yield(folder)
        allow(folder).to receive(:portal_access_mode=); allow(folder).to receive(:portal_ids=); allow(folder).to receive(:save!)
      end
      it 'sets specific mode and portal_ids on folder' do
        expect(folder).to receive(:portal_access_mode=).with(:specific); expect(folder).to receive(:portal_ids=).with([10]); expect(folder).to receive(:save!)
        worker.send(:migrate_solution_folder_portals_from_category_mapping!, account)
      end
    end
  end
end
