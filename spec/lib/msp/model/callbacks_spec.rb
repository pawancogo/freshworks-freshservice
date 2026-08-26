# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::Msp::Model::Callbacks, type: :unit do
  include WorkspacesHelper
  describe '#callbacks for account' do
    before do
      # TODO: Remove Rails/ApplicationRecord cop configuration when moving to gem
      # This is added to ActiveRecord::Base to manually include the callbacks module in tests
      class Sample < ActiveRecord::Base
        include FreshserviceSdk::Msp::Model::Callbacks
        # Using existing model here. When moving to a gem, we can create a new model for the tests alone
        self.table_name = "ca_folders"
        before_save_for_account mode: :itsm do
          self.name = 'itsm'
        end
        before_save_for_account mode: :msp do
          self.name = 'msp'
        end
      end
    end

    after do
      Object.send(:remove_const, :Sample)
    end

    it 'executes the callback for itsm account' do
      sample = Sample.create
      expect(sample.name).to eq('itsm')
    end

    it 'executes the callback for msp account', account_mode: :msp do
      sample = Sample.create
      expect(sample.name).to eq('msp')
    end
  end

  describe '#callbacks for workspace' do
    let(:workspace) do
      create_workspace
    end

    before do
      class Sample < ActiveRecord::Base
        include FreshserviceSdk::Msp::Model::Callbacks
        # Using existing model here. When moving to a gem, we can create a new model for the tests alone
        self.table_name = "ca_folders"

        before_validation_for_workspace strategy: :workspace do
          self.name = 'workspace'
        end
        before_validation_for_workspace strategy: :client do
          self.name = 'client'
        end
        after_commit_for_workspace :commit_method_for_client, strategy: :client, on: :create
        after_commit_for_workspace :commit_method_for_workspace, strategy: :workspace, on: :create

        private

        def commit_method_for_client
        end

        def commit_method_for_workspace
        end
      end
    end

    after do
      Object.send(:remove_const, :Sample)
    end

    context 'when strategy is not set' do
      it 'does not execute any callback' do
        sample = Sample.create
        expect(sample.name).to be_nil
      end
    end

    context 'when strategy is workspace' do
      before do
        workspace.create_workspace_strategy(strategy_type: :workspace, meta_data: {})
      end

      it 'executes the callback for workspace strategy' do
        sample = Sample.create
        expect(sample.name).to eq('workspace')
      end

      it 'executes the after commit callback on create' do
        sample = Sample.new
        allow(sample).to receive(:commit_method_for_workspace)
        sample.save
        expect(sample).to have_received(:commit_method_for_workspace)
      end

      it 'does not execute the after commit callback on update' do
        sample = Sample.create
        allow(sample).to receive(:commit_method_for_workspace)
        sample.update(name: 'new_name')
        expect(sample).not_to have_received(:commit_method_for_workspace)
      end
    end

    context 'when strategy is client', account_mode: :msp do
      before do
        workspace.create_workspace_strategy(strategy_type: :client, meta_data: {})
      end

      it 'executes the callback for client strategy' do
        sample = Sample.create
        expect(sample.name).to eq('client')
      end

      it 'executes the after commit callback on create' do
        sample = Sample.new
        allow(sample).to receive(:commit_method_for_client)
        sample.save
        expect(sample).to have_received(:commit_method_for_client)
      end

      it 'does not execute the after commit callback on update' do
        sample = Sample.create
        allow(sample).to receive(:commit_method_for_client)
        sample.update(name: 'new_name')
        expect(sample).not_to have_received(:commit_method_for_client)
      end
    end
  end
end
