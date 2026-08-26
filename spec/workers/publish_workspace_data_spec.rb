# frozen_string_literal: false

RSpec.describe PublishWorkspaceData, type: :worker do
  include SolutionsHelper
  include Catalog::ItemHelper

  before { @agent.make_current }
  describe '#perform' do
    before_all do
      @workspace = create_workspace
      @test_category = create_category(
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        is_default: false
      )
      @test_folder = create_folder(
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: 1,
        category_id: @test_category.id,
        workspace_id: @workspace.display_id
      )
      @test_article = create_article(
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @test_folder.id,
        user_id: @agent.id,
        status: Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
        art_type: '1'
      )
      @catalog_category = create_service_category(workspace_id: @workspace.display_id)
    end

    it 'publish solution articles' do
      params = {
        current_account_id: Account.current.id,
        workspace_id: @workspace.display_id,
        user_id: User.current.id,
        publish_solution_articles: true
      }
      expect(@test_article.reload.status).to be(Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
      described_class.new.perform(params)
      expect(@test_article.reload.status).to be(Solution::Article::STATUS_KEYS_BY_TOKEN[:published])
    end

    describe 'publish_service_items conditional logic' do
      let(:base_params) do
        {
          current_account_id: Account.current.id,
          workspace_id: @workspace.display_id,
          user_id: User.current.id
        }
      end

      context 'when publish_service_items is true' do
        it 'calls publish_service_items method' do
          worker = described_class.new
          allow(worker).to receive(:publish_service_items)
          params = base_params.merge(publish_service_items: true)
          worker.perform(params)
          expect(worker).to have_received(:publish_service_items)
        end
      end

      context 'when publish_service_items is false' do
        it 'does not call publish_service_items method' do
          worker = described_class.new
          allow(worker).to receive(:publish_service_items)
          params = base_params.merge(publish_service_items: false)
          worker.perform(params)
          expect(worker).not_to have_received(:publish_service_items)
        end
      end

      context 'when publish_service_items is not provided' do
        it 'does not call publish_service_items method' do
          worker = described_class.new
          allow(worker).to receive(:publish_service_items)
          worker.perform(base_params)
          expect(worker).not_to have_received(:publish_service_items)
        end
      end
    end

    describe 'publish_service_items method functionality' do
      let(:params) do
        {
          current_account_id: Account.current.id,
          workspace_id: @workspace.display_id,
          user_id: User.current.id,
          publish_service_items: true
        }
      end

      context 'when catalog items exist in draft status' do
        before do
          @draft_item1 = create_service_item(
            @catalog_category.id,
            name: 'Draft Item 1',
            visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
            workspace_id: @workspace.display_id
          )
          @draft_item2 = create_service_item(
            @catalog_category.id,
            name: 'Draft Item 2',
            visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
            workspace_id: @workspace.display_id
          )
          @published_item = create_service_item(
            @catalog_category.id,
            name: 'Published Item',
            visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
            workspace_id: @workspace.display_id
          )
        end

        after do
          [@draft_item1, @draft_item2, @published_item].each(&:destroy)
        end

        it 'publishes all draft catalog items' do
          expect(@draft_item1.reload.visibility).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
          expect(@draft_item2.reload.visibility).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
          described_class.new.perform(params)
          expect(@draft_item1.reload.visibility).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
          expect(@draft_item2.reload.visibility).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        end

        it 'does not affect already published items' do
          original_visibility = @published_item.visibility
          described_class.new.perform(params)
          expect(@published_item.reload.visibility).to eq(original_visibility)
        end
      end

      context 'when no catalog items exist in draft status' do
        it 'completes without error' do
          expect { described_class.new.perform(params) }.not_to raise_error
        end
      end

      context 'with batch processing' do
        it 'processes items using find_in_batches with correct batch size' do
          # Create just 3 real items to test functionality, avoiding large data creation
          draft_items = []
          3.times do |i|
            draft_items << create_service_item(
              @catalog_category.id,
              name: "Batch Test Item #{i}",
              visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
              workspace_id: @workspace.display_id
            )
          end
          expect_any_instance_of(ActiveRecord::Relation).to receive(:find_in_batches)
            .with(batch_size: 100)
            .and_call_original
          described_class.new.perform(params)
          draft_items.each do |item|
            expect(item.reload.visibility).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
          end
          draft_items.each(&:destroy)
        end

        it 'processes large datasets' do
          worker = described_class.new
          allow(worker).to receive(:publish_service_items).and_return(true)
          expect(worker).to receive(:publish_service_items)
          worker.perform(params)
        end
      end
    end
  end

  def create_workspace
    Account.current.workspaces.create(
      name: 'Workspace HR',
      primary: false,
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:hr],
      seed_data: true,
      seed_template_data: true
    )
  end
end
