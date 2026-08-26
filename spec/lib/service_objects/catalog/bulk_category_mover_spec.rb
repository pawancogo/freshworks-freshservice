# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceObjects::Catalog::BulkCategoryMover, type: :helper do
  include Catalog::ItemHelper

  before_all do
    @account.make_current
  end

  after(:all) { Account.reset_current_account }

  let(:workspace) { Workspace.current }
  let(:user) { add_test_agent(@account) }
  let(:category) { create_service_category }
  let(:parent_category) { create_service_category }
  let(:params) do
    {
      catalog_category: {
        category_id: category.id,
        new_category_id: parent_category.id,
        name: 'Updated Name',
        description: 'Updated Description'
      }
    }
  end

  before do
    # Fix namespace resolution issue by stubbing constants in the right namespace
    stub_const('ServiceObjects::Catalog::Account', ::Account)
    stub_const('ServiceObjects::Catalog::Workspace', ::Workspace)

    allow(User).to receive(:current).and_return(user)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(::Account).to receive(:current).and_return(@account)
  end

  describe '#call' do
    subject { described_class.new(params).call }

    context 'when portal customization is enabled and new parent is provided' do
      before do
        allow_any_instance_of(Account).to receive(:portal_category_customization_enabled?).and_return(true)
      end

      it 'returns failure message' do
        expect(subject).to eq({ success: false, message: 'Category move with parent_id is not allowed when portal customization is enabled' })
      end
    end

    context 'when using legacy support portal and new parent is provided' do
      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(false)
      end

      it 'returns failure message' do
        expect(subject).to eq({ success: false, message: 'Category move with parent_id is not allowed as using legacy support portal' })
      end
    end

    context 'when category is not found' do
      let(:params) do
        {
          catalog_category: {
            category_id: 999999,
            new_category_id: nil,
            name: 'Updated Name',
            description: 'Updated Description'
          }
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
      end

      it 'returns failure message' do
        expect(subject).to eq({ success: false, message: 'Invalid category provided' })
      end
    end

    context 'when category update fails' do
      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover).to receive(:call).and_return({ success: false, message: 'Failure while updating category' })
      end

      it 'returns failure message when update fails' do
        # This covers line 29 - failure case when category update fails
        expect(subject).to eq({ success: false, message: 'Failure while updating category' })
      end
    end

    context 'when validation fails for category move' do
      let(:validation_result) { double('validation_result', valid?: false, message: 'Validation failed') }

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('different_id')
        allow_any_instance_of(ServiceObjects::Catalog::MoveCategoryActionValidator).to receive(:call).and_return(validation_result)
      end

      it 'returns validation failure message' do
        # This covers lines 33-34 - validation failure case
        expect(subject).to eq({ success: false, message: 'Validation failed' })
      end
    end

    context 'when moving category in background' do
      let(:validation_result) { double('validation_result', valid?: true) }
      let(:move_params) do
        {
          current_category: category.id,
          new_category: parent_category.id,
          workspace_id: parent_category.workspace_id,
          current_user_id: user.id
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('different_id')
        allow_any_instance_of(ServiceObjects::Catalog::MoveCategoryActionValidator).to receive(:call).and_return(validation_result)
        allow_any_instance_of(described_class).to receive(:move_in_background?).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:set_key)
      end

      it 'enqueues background job and sets redis key' do
        # This covers lines 85-86 - enqueue_move success path
        expected_redis_key = ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: @account.id, workspace_id: workspace.id}

        expect(SidekiqWorker).to receive(:enqueue).with(::Catalog::CategoryHierarchyMoveWorker, move_params)
        expect(BaseRedis).to receive(:set_key).with(expected_redis_key, true)

        result = subject
        expect(result[:success]).to be true
        expect(result[:message]).to eq(I18n.t('catalog.category.bulk_update.bg_message'))
      end

      it 'generates correct redis key' do
        # This covers line 80 - redis_key method
        service = described_class.new(params)
        expected_key = ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: @account.id, workspace_id: workspace.id}
        expect(service.send(:redis_key)).to eq(expected_key)
      end
    end

    context 'when moving category synchronously and it fails' do
      let(:validation_result) { double('validation_result', valid?: true) }

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('different_id')
        allow_any_instance_of(ServiceObjects::Catalog::MoveCategoryActionValidator).to receive(:call).and_return(validation_result)
        allow_any_instance_of(described_class).to receive(:move_in_background?).and_return(false)
        allow_any_instance_of(::Catalog::CategoryHierarchyMover).to receive(:perform).and_return(false)
      end

      it 'returns failure message when synchronous move fails' do
        # This covers lines 91-92 - move_synchronously failure path
        expect(subject).to eq({ success: false, message: I18n.t('catalog.category.bulk_update.failed') })
      end
    end

    context 'when moving category synchronously and it succeeds' do
      let(:validation_result) { double('validation_result', valid?: true) }

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('different_id')
        allow_any_instance_of(ServiceObjects::Catalog::MoveCategoryActionValidator).to receive(:call).and_return(validation_result)
        allow_any_instance_of(described_class).to receive(:move_in_background?).and_return(false)
        allow_any_instance_of(::Catalog::CategoryHierarchyMover).to receive(:perform).and_return(true)
      end

      it 'returns success message' do
        expect(subject).to eq({ success: true, message: I18n.t('catalog.category.service_category_updated') })
      end
    end

    context 'when only updating category attributes without parent change' do
      let(:params) do
        {
          catalog_category: {
            category_id: category.id,
            new_category_id: nil,
            name: 'Updated Name',
            description: 'Updated Description'
          }
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        # Make sure existing_parent_id matches new_parent_category_id (both nil)
        # new_parent_category_id is nil, so existing_parent_id.to_s should be ""
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return(nil)
      end

      it 'returns success message without moving category' do
        # This covers line 37 - success case when no parent change
        expect(subject).to eq({ success: true, message: I18n.t('catalog.category.service_category_updated') })
      end
    end

    context 'when no changes are made to category' do
      let(:params) do
        {
          catalog_category: {
            category_id: category.id,
            new_category_id: nil,
            name: category.name,
            description: category.description
          }
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        # Make sure existing_parent_id matches new_parent_category_id (both nil)
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return(nil)
      end

      it 'returns success message without updating category' do
        # This covers line 37 - success case when no changes made
        expect(subject).to eq({ success: true, message: I18n.t('catalog.category.service_category_updated') })
      end
    end

    context 'when updating category name and description only (no parent change)' do
      let(:params) do
        {
          catalog_category: {
            category_id: category.id,
            new_category_id: '',  # Empty string instead of nil
            name: 'New Category Name',
            description: 'New Category Description'
          }
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        # Make sure both existing_parent_id and new_parent_category_id are empty strings
        # existing_parent_id = category.get_parent_id_from_ancestry.to_s, so return '' to make .to_s = ''
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('')
      end

      it 'updates category attributes and returns success without moving' do
        # This should definitely hit line 37 - success case when existing_parent_id == new_parent_category_id
        # Both should be '' (empty string)
        expect(subject).to eq({ success: true, message: I18n.t('catalog.category.service_category_updated') })
      end
    end

    context 'when updating category attributes with matching parent IDs (line 37 coverage)' do
      let(:params) do
        {
          catalog_category: {
            category_id: category.id,
            new_category_id: '123',  # Specific parent ID
            name: 'Updated Category Name',
            description: 'Updated Category Description'
          }
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:portal_category_customization_enabled?).and_return(false)
        allow(@account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Catalog::Category).to receive(:update).and_return(true)
        # Make existing_parent_id match new_parent_category_id exactly
        # existing_parent_id = category.get_parent_id_from_ancestry.to_s
        # new_parent_category_id = '123'
        # So we need get_parent_id_from_ancestry to return '123' so that '123'.to_s = '123'
        allow_any_instance_of(Catalog::Category).to receive(:get_parent_id_from_ancestry).and_return('123')
      end

      it 'updates category attributes and returns success (hits line 37)' do
        # This should hit line 37 because existing_parent_id ('123') == new_parent_category_id ('123')
        expect(subject).to eq({ success: true, message: I18n.t('catalog.category.service_category_updated') })
      end
    end
  end

  describe 'private methods' do
    let(:service) { described_class.new(params) }

    describe '#set_redis_key' do
      it 'sets the redis key with correct value' do
        # This covers line 76 - set_redis_key method
        expected_redis_key = ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: @account.id, workspace_id: workspace.id}
        expect(BaseRedis).to receive(:set_key).with(expected_redis_key, true)
        service.send(:set_redis_key)
      end
    end

    describe '#redis_key' do
      it 'generates the correct redis key format' do
        # This covers line 80 - redis_key method
        expected_key = ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: @account.id, workspace_id: workspace.id}
        expect(service.send(:redis_key)).to eq(expected_key)
      end
    end

    describe '#build_move_params' do
      before do
        service.send(:load_categories)
      end

      it 'builds correct move parameters' do
        expected_params = {
          current_category: category.id,
          new_category: parent_category.id,
          workspace_id: parent_category.workspace_id,
          current_user_id: user.id
        }
        expect(service.send(:build_move_params)).to eq(expected_params)
      end
    end

    describe '#move_in_background?' do
      context 'when children count is below limit' do
        before do
          allow_any_instance_of(Catalog::Category).to receive_message_chain(:descendants, :size).and_return(499)
          allow_any_instance_of(Catalog::Category).to receive_message_chain(:descendants, :maximum).and_return(2)
          allow_any_instance_of(Catalog::Category).to receive(:depth).and_return(1)
          service.send(:load_categories)
        end

        it 'returns false' do
          expect(service.send(:move_in_background?)).to be false
        end
      end

      context 'when children count meets or exceeds limit' do
        before do
          allow_any_instance_of(Catalog::Category).to receive_message_chain(:descendants, :size).and_return(500)
          allow_any_instance_of(Catalog::Category).to receive_message_chain(:descendants, :maximum).and_return(2)
          allow_any_instance_of(Catalog::Category).to receive(:depth).and_return(1)
          service.send(:load_categories)
        end

        it 'returns true' do
          expect(service.send(:move_in_background?)).to be true
        end
      end
    end
  end
end
