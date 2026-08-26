# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Catalog::Items::Access, type: :unit do
  include Catalog::ItemHelper
  include GroupHelper
  include Itil::RequesterGroupHelper
  include UsersHelper
  include WorkspaceHelper

  let(:test_class) do
    Class.new do
      include Support::Catalog::Items::Access

      attr_accessor :current_user, :current_account

      def initialize(current_user, current_account)
        @current_user = current_user
        @current_account = current_account
      end
    end
  end

  before_all do
    @account.make_current
    @category = create_service_category
    @requester_group = create_requester_group(@account)
    @item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: { group_id: @requester_group.id })
    @user = create_dummy_customer
    @agent = add_test_agent(@account)
  end

  let(:access_instance) { test_class.new(@user, @account) }

  describe '#item_not_visible?' do
    context 'when account mode is ITSM' do
      context 'when the item is visible' do
        before do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with(:item_visibility, @item, @user.tagged_workspace_id).and_return(true)
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('force_visibility_for_admin_in_support?').and_call_original
        end

        it 'returns true (item is not visible) regardless of group visibility' do
          result = access_instance.send(:item_not_visible?, @item, @user)
          expect(result).to be_truthy
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when the item is not visible in the workspace' do
        before do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with(:item_visibility, @item, @user.tagged_workspace_id).and_return(false)
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
        end

        it 'returns false (item is not visible)' do
          result = access_instance.send(:item_not_visible?, @item, @user)
          expect(result).to be_falsey
        end

        it 'returns false for agent users' do
          result = access_instance.send(:item_not_visible?, @item, @agent)
          expect(result).to be_falsey
        end

        context 'when user is nil and current_user is an agent' do
          before(:each) do
            allow(access_instance.current_user).to receive(:agent?).and_return(true)
            allow(access_instance).to receive(:requester).and_return(@user)
          end

          it 'returns false ' do
            result = access_instance.send(:item_not_visible?, @item, nil)
            expect(result).to be_falsey
          end
        end

        context 'when user is nil and current_user is not an agent' do
          before(:each) do
            allow(access_instance.current_user).to receive(:agent?).and_return(false)
            allow(access_instance).to receive(:requester).and_return(@user)
          end

          it 'returns false ' do
            result = access_instance.send(:item_not_visible?, @item, nil)
            expect(result).to be_falsey
          end
        end
      end
    end
  end
end
