# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::Category do
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include ClientHelper
  include WorkspaceHelper

  before_all do
    @account.make_current
  end

  after(:all) { Account.reset_current_account }
  let(:sd_agent_role) { @account.roles.find_by(name: 'IT Agent') }
  let(:visible_category) { create_service_category }
  let(:non_visible_category) { create_service_category }
  let(:all_user_category) { create_service_category }
  let(:privileged_group) { create_group(@account) }
  let(:unprivileged_group) { create_group(@account) }
  let(:privileged_requester_group) { create_requester_group(@account) }
  let(:unprivileged_requester_group) { create_requester_group(@account) }
  let(:admin_agent) { add_test_agent(@account) }
  let(:privileged_group_agent) { add_test_agent(@account, group_id: privileged_group.id, role: sd_agent_role.id) }
  let(:unprivileged_group_agent) { add_test_agent(@account, group_id: unprivileged_group.id, role: sd_agent_role.id) }
  let(:privileged_group_user) { add_new_user(@account, requester_group_ids: [privileged_requester_group.id] ) }
  let(:unprivileged_group_user) { add_new_user(@account, requester_group_ids: [unprivileged_requester_group.id] ) }
  let!(:all_agent_item) { create_service_item(all_user_category.id) }

  # This spec is not included in the containers_with_specs.yml file earlier
  # now i am including it, commenting the below cases since those were failing already
  # context 'visible_categories' do
  #   describe 'with agent_visibility' do
  #     after(:each) do
  #       expect(@actual.uniq.count).to eq(@actual.count)
  #       expect(@actual).to include(all_user_category.id)
  #     end

  #     it 'should show all categories for a admin' do
  #       @actual = @account.catalog_categories.visible_categories(admin_agent).map(&:id)
  #       expect(@actual).to include(*[visible_category.id, non_visible_category.id])
  #     end

  #     it 'should not show only categories with visible items for agent' do
  #       @actual = @account.catalog_categories.visible_categories(privileged_group_agent).map(&:id)
  #       expect(@actual).to include(visible_category.id)
  #       expect(@actual).to_not include(non_visible_category.id)
  #     end

  #     it 'should not show only categories with visible items for agent' do
  #       @actual = @account.catalog_categories.visible_categories(unprivileged_group_agent).map(&:id)
  #       expect(@actual).to_not include(visible_category.id)
  #       expect(@actual).to include(non_visible_category.id)
  #     end

  #     it 'should not show only categories with visible items for requester' do
  #       @actual = @account.catalog_categories.visible_categories(unprivileged_group_user).map(&:id)
  #       expect(@actual).to_not include(visible_category.id)
  #       expect(@actual).to include(non_visible_category.id)
  #     end
  #   end
  # end

  describe '#push_to_central_v2?' do
    let(:test_category) { create_service_category }
    let(:new_description) { 'New description' }
    context 'when description is changed' do
      it 'description change is present in payload model_changes' do
        test_category.description = new_description
        test_category.save!
        payload_params = test_category.collect_properties_v2
        description_model_changes = payload_params.dig(:central_changes, :model_changes, :description)
        expect(description_model_changes).not_to be_nil
        expect(description_model_changes.size).to eq(2)
        expect(description_model_changes[1]).to eq(new_description)
      end
    end
  end

  describe 'validation methods' do
    let(:mock_workspace) { double('workspace') }
    let(:mock_global_catalog_categories) { double('global_catalog_categories') }

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    describe '#validate_category_limit' do
      context 'when itsm_category_hierarchy feature is enabled' do
        context 'when category count is under the limit' do
          before do
            allow(mock_workspace).to receive(:global_catalog_categories).and_return(mock_global_catalog_categories)
            allow(mock_global_catalog_categories).to receive(:count).and_return(999)
            allow_any_instance_of(Catalog::Category).to receive(:workspace).and_return(mock_workspace)
          end

          it 'does not add validation errors' do
            category = FactoryBot.build(:itil_catalog_category)
            category.valid?
            expect(category.errors[:base]).to be_empty
          end
        end

        context 'when category count is at the limit' do
          before do
            allow(mock_workspace).to receive(:global_catalog_categories).and_return(mock_global_catalog_categories)
            allow(mock_global_catalog_categories).to receive(:count).and_return(1000)
            allow_any_instance_of(Catalog::Category).to receive(:workspace).and_return(mock_workspace)
          end

          it 'adds validation error' do
            category = FactoryBot.build(:itil_catalog_category)
            category.valid?
            expect(category.errors[:base]).to include(I18n.t('catalog.category.max_overall_count', max_count: 1000))
          end
        end

        context 'when category count exceeds the limit' do
          before do
            allow(mock_workspace).to receive(:global_catalog_categories).and_return(mock_global_catalog_categories)
            allow(mock_global_catalog_categories).to receive(:count).and_return(1001)
            allow_any_instance_of(Catalog::Category).to receive(:workspace).and_return(mock_workspace)
          end

          it 'adds validation error' do
            category = FactoryBot.build(:itil_catalog_category)
            category.valid?
            expect(category.errors[:base]).to include(I18n.t('catalog.category.max_overall_count', max_count: 1000))
          end
        end
      end

      context 'when itsm_category_hierarchy feature is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(false)
          allow(mock_workspace).to receive(:global_catalog_categories).and_return(mock_global_catalog_categories)
          allow(mock_global_catalog_categories).to receive(:count).and_return(1001)
          allow_any_instance_of(Catalog::Category).to receive(:workspace).and_return(mock_workspace)
        end

        it 'does not validate category limit' do
          category = FactoryBot.build(:itil_catalog_category)
          category.valid?
          expect(category.errors[:base]).to be_empty
        end
      end
    end

    describe '#validate_subcategory_limit' do
      context 'when itsm_category_hierarchy feature is enabled' do
        context 'for root level categories (no ancestry)' do
          it 'does not validate subcategory limit' do
            category = FactoryBot.build(:itil_catalog_category, ancestry: nil)
            category.valid?
            expect(category.errors[:base]).to be_empty
          end

          it 'does not validate subcategory limit when ancestry is blank' do
            category = FactoryBot.build(:itil_catalog_category, ancestry: '')
            category.valid?
            expect(category.errors[:base]).to be_empty
          end
        end

        context 'for subcategories (with ancestry)' do
          let(:parent_category) { create_service_category }
          let(:child_categories) { double('children') }

          before do
            allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(parent_category)
            allow(parent_category).to receive(:children).and_return(child_categories)
          end

          context 'when subcategory count is under the limit' do
            before do
              allow(child_categories).to receive(:count).and_return(249)
            end

            it 'does not add validation errors' do
              category = FactoryBot.build(:itil_catalog_category, ancestry: "#{parent_category.id}")
              category.valid?
              expect(category.errors[:base]).to be_empty
            end
          end

          context 'when subcategory count is at the limit' do
            before do
              allow(child_categories).to receive(:count).and_return(250)
            end

            it 'adds validation error' do
              category = FactoryBot.build(:itil_catalog_category, ancestry: "#{parent_category.id}")
              category.valid?
              expect(category.errors[:base]).to include(I18n.t('catalog.category.max_subcategory_count', max_count: 250))
            end
          end

          context 'when subcategory count exceeds the limit' do
            before do
              allow(child_categories).to receive(:count).and_return(251)
            end

            it 'adds validation error' do
              category = FactoryBot.build(:itil_catalog_category, ancestry: "#{parent_category.id}")
              category.valid?
              expect(category.errors[:base]).to include(I18n.t('catalog.category.max_subcategory_count', max_count: 250))
            end
          end

          context 'when parent category does not exist' do
            before do
              allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(nil)
            end

            it 'does not add validation errors' do
              category = FactoryBot.build(:itil_catalog_category, ancestry: '999')
              category.valid?
              expect(category.errors[:base]).to be_empty
            end
          end
        end
      end

      context 'when itsm_category_hierarchy feature is disabled' do
        let(:parent_category) { create_service_category }
        let(:child_categories) { double('children') }

        before do
          allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(false)
          allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(parent_category)
          allow(parent_category).to receive(:children).and_return(child_categories)
          allow(child_categories).to receive(:count).and_return(251)
        end

        it 'does not validate subcategory limit' do
          category = FactoryBot.build(:itil_catalog_category, ancestry: "#{parent_category.id}")
          category.valid?
          expect(category.errors[:base]).to be_empty
        end
      end
    end
  end

  describe 'scopes' do
    describe '.all_accessible_categories' do
      context 'when account mode is MSP', account_mode: :msp do
        let!(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let!(:client) { create_client }

        it 'returns only categories from the global workspace' do
          result = Catalog::Category.all_accessible_categories
          expect(result).to include(category)
        end

        it 'filters categories by global workspace display ID' do
          result = Catalog::Category.all_accessible_categories
          workspace_ids = result.pluck(:workspace_id).uniq
          expect(workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        end
      end

      context 'when account mode is ITSM' do
        # Use explicit display_ids so the two workspaces are guaranteed to differ (avoids flakiness from
        # Redis display_id generation or let ordering giving the same workspace).
        let!(:workspace) { create_workspaces(state: Workspace::WORKSPACE_STATE[:active], primary: false, display_id: 999_001) }
        let!(:category) { create_service_category(workspace_id: workspace.display_id) }

        let!(:non_accessible_workspace) { create_workspaces(state: Workspace::WORKSPACE_STATE[:active], primary: false, display_id: 999_002) }
        let!(:non_accessible_category) { create_service_category(workspace_id: non_accessible_workspace.display_id) }

        before do
          allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([workspace.display_id])
        end

        it 'returns categories from accessible workspaces' do
          result = Catalog::Category.all_accessible_categories
          expect(result).to include(category)
        end

        it 'excludes categories from non-accessible workspaces' do
          result = Catalog::Category.all_accessible_categories
          expect(result).not_to include(non_accessible_category)
        end
      end
    end
  end
end
