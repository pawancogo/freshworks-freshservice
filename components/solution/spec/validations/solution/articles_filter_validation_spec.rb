# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::ArticlesFilterValidation, type: :validation do
  include SolutionsHelper
  include Solution::ArticlesTestHelperMethods

  let(:account) { Account.current }
  let(:agent) { add_test_agent(account) }
  let(:folder) { get_folder }

  before do
    account.make_current
    @agent = agent
    agent.make_current
  end

  describe 'clone validations' do
    describe 'ids' do
      it 'requires ids to be present' do
        validation = described_class.new({})
        validation.valid?(:clone)
        expect(validation.errors[:ids]).to be_present
      end

      it 'requires ids to be an array of positive integers' do
        validation = described_class.new(ids: [1, 0, 'abc'], destination_folder_id: folder.id)
        validation.valid?(:clone)
        expect(validation.errors[:ids]).to be_present
      end

      it 'is valid with array of positive integers' do
        validation = described_class.new(ids: [1, 2, 3], destination_folder_id: folder.id)
        allow(validation).to receive(:user_can_publish_to_destination_folder?).and_return(true)
        expect(validation.valid?(:clone)).to be true
      end
    end

    describe 'destination_folder_id' do
      it 'requires destination_folder_id to be present' do
        validation = described_class.new(ids: [1, 2, 3])
        validation.valid?(:clone)
        expect(validation.errors[:destination_folder_id]).to be_present
      end

      it 'requires destination_folder_id to be a positive integer' do
        validation = described_class.new(ids: [1, 2, 3], destination_folder_id: -1)
        validation.valid?(:clone)
        expect(validation.errors[:destination_folder_id]).to be_present
      end
    end

    describe 'destination folder access' do
      context 'when folder does not exist' do
        it 'denies access' do
          validation = described_class.new(ids: [1, 2, 3], destination_folder_id: 99999)
          validation.valid?(:clone)
          expect(validation.errors[:destination_folder_id]).to be_present
        end
      end

      context 'when user is not an agent' do
        it 'denies access' do
          validation = described_class.new(ids: [1, 2, 3], destination_folder_id: folder.id)
          allow(User.current).to receive(:agent?).and_return(false)
          validation.valid?(:clone)
          expect(validation.errors[:destination_folder_id]).to be_present
        end
      end

      context 'when user has all_solutions_permission' do
        it 'allows access' do
          validation = described_class.new(ids: [1, 2, 3], destination_folder_id: folder.id)
          allow(User.current).to receive(:agent?).and_return(true)
          allow(User.current.agent).to receive(:all_solutions_permission).with(:publish_solution).and_return(true)
          expect(validation.valid?(:clone)).to be true
        end
      end

      context 'when user has managing folder and workspace permissions' do
        it 'allows access' do
          validation = described_class.new(ids: [1, 2, 3], destination_folder_id: folder.id)
          allow(User.current).to receive(:agent?).and_return(true)
          allow(User.current.agent).to receive(:all_solutions_permission).with(:publish_solution).and_return(false)
          allow(Solution::Folder).to receive(:all_managing_folders).and_return(double(ids: [folder.id]))
          allow(User.current).to receive(:user_workspace_ids).with(:publish_solution).and_return([folder.workspace_id])
          expect(validation.valid?(:clone)).to be true
        end
      end

      context 'when user does not have proper permissions' do
        it 'denies access' do
          validation = described_class.new(ids: [1, 2, 3], destination_folder_id: folder.id)
          allow(User.current).to receive(:agent?).and_return(true)
          allow(User.current.agent).to receive(:all_solutions_permission).with(:publish_solution).and_return(false)
          allow(Solution::Folder).to receive(:all_managing_folders).and_return(double(ids: []))
          allow(User.current).to receive(:user_workspace_ids).and_return([])
          validation.valid?(:clone)
          expect(validation.errors[:destination_folder_id]).to be_present
        end
      end
    end
  end
end
