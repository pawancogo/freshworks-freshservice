# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesTestHelperMethods)
    include SolutionsHelper
    include WorkspaceHelper
    include(ControllerTestHelper)

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end

    describe '#create' do
      context 'copilot analytics for article generator' do
        let(:params) do
          { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], folder_id: get_folder.id, source: 'generative_ai', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        end

        it 'should send copilot analytics and user has copilot abilities' do
          @user.make_current
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          allow(@user).to receive(:privilege?).with(:publish_solution).and_return(true)
          allow_any_instance_of(described_class).to receive(:check_folder_permission).and_return(true)
          allow_any_instance_of(described_class).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(described_class).to receive(:current_user).and_return(@user)
          allow(::Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double('PushToCentral', call: nil))

          expect(::Freddy::CopilotReportsGenerate).to receive(:new).and_return(double('CopilotReportsGenerate', call: nil))

          post(:create, construct_params(params))
          expect(response).to have_http_status(:created)

          article = Solution::Article.last
          expect(article).to be_present
          expect(article.generative_ai?).to be true
        end

        it 'should not send copilot analytics when user does not have copilot abilities' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
          allow(@user).to receive(:privilege?).with(:publish_solution).and_return(true)
          allow_any_instance_of(described_class).to receive(:check_folder_permission).and_return(true)
          allow_any_instance_of(described_class).to receive(:allowed_to_access?).and_return(true)

          expect(::Freddy::CopilotReportsGenerate).not_to receive(:new)

          post(:create, construct_params(params))
          expect(response).to have_http_status(:created)
        end
      end
    end

    describe '#update' do
      context 'copilot analytics for article generator' do
        let(:folder) { get_folder_without_approval_settings }

        def build_draft_article(source:)
          create_article(
            title: 'Draft article',
            description: '<p>Body</p>',
            status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft],
            art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
            user_id: @user.id,
            folder_id: folder.id,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            source: source
          )
        end

        before do
          allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(true)
          @user.make_current
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          allow(@user).to receive(:privilege?).with(:publish_solution).and_return(true)
          allow_any_instance_of(described_class).to receive(:check_folder_permission).and_return(true)
          allow_any_instance_of(described_class).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(described_class).to receive(:current_user).and_return(@user)
          allow(::Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double('PushToCentral', call: nil))
        end

        context 'when generative_ai? is true and request is not draft-to-published' do
          let!(:article) { build_draft_article(source: Solution::Article.sources[:generative_ai]) }

          it 'sends copilot analytics on draft save (title only, no status in params)' do
            expect(article.generative_ai?).to be true

            expect(::Freddy::CopilotReportsGenerate).to receive(:new).and_return(double('CopilotReportsGenerate', call: nil))

            put(:update, construct_params({ id: article.id }, { title: 'Updated draft title' }))

            expect(response).to have_http_status(:ok)
          end

          it 'sends copilot analytics when status in params is draft (not a publish transition)' do
            expect(::Freddy::CopilotReportsGenerate).to receive(:new).and_return(double('CopilotReportsGenerate', call: nil))

            put(
              :update,
              construct_params(
                { id: article.id },
                {
                  title: 'Draft still',
                  status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft],
                  folder_id: folder.id,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                }
              )
            )

            expect(response).to have_http_status(:ok)
          end
        end

        context 'when generative_ai? is true and request is draft-to-published' do
          let!(:article) { build_draft_article(source: Solution::Article.sources[:generative_ai]) }
          let(:published_key) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] }

          it 'does not send copilot analytics on publish' do
            expect(article.generative_ai?).to be true

            expect(::Freddy::CopilotReportsGenerate).not_to receive(:new)

            put(
              :update,
              construct_params(
                { id: article.id },
                {
                  status: published_key,
                  folder_id: folder.id,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                }
              )
            )

            expect(response).to have_http_status(:ok)
          end

          it 'does not send copilot analytics when published status is only top-level params[:status]' do
            expect(article.generative_ai?).to be true
            expect(::Freddy::CopilotReportsGenerate).not_to receive(:new)

            put(
              :update,
              construct_params(
                { id: article.id, status: published_key },
                {
                  title: article.title,
                  description: article.description,
                  folder_id: folder.id,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                }
              )
            )

            expect(response).to have_http_status(:ok)
          end
        end

        context 'when generative_ai article is already published' do
          let!(:article) do
            create_article(
              title: 'Published AI article',
              description: '<p>Body</p>',
              status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
              art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
              user_id: @user.id,
              folder_id: folder.id,
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              source: Solution::Article.sources[:generative_ai]
            )
          end

          it 'sends copilot analytics when saving edits (prev_status published; not draft-to-published)' do
            expect(article.generative_ai?).to be true

            expect(::Freddy::CopilotReportsGenerate).to receive(:new).and_return(double('CopilotReportsGenerate', call: nil))

            put(
              :update,
              construct_params(
                { id: article.id },
                {
                  title: 'Updated published title',
                  status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
                  folder_id: folder.id,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                }
              )
            )

            expect(response).to have_http_status(:ok)
          end
        end

        context 'when generative_ai? is false' do
          let!(:article) { build_draft_article(source: Solution::Article.sources[:agent_portal]) }

          it 'does not send copilot analytics on draft save (condition false: not generative_ai)' do
            expect(article.generative_ai?).to be false

            expect(::Freddy::CopilotReportsGenerate).not_to receive(:new)

            put(:update, construct_params({ id: article.id }, { title: 'Non-AI title update' }))

            expect(response).to have_http_status(:ok)
          end

          it 'does not send copilot analytics on publish (condition false: not generative_ai)' do
            expect(article.generative_ai?).to be false

            expect(::Freddy::CopilotReportsGenerate).not_to receive(:new)

            put(
              :update,
              construct_params(
                { id: article.id },
                {
                  status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
                  folder_id: folder.id,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                }
              )
            )

            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    describe 'private helpers: publishing_action?, status_set_to_published?, not_already_published?' do
      let(:published_key) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] }
      let(:draft_key) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] }
      let(:folder) { get_folder_without_approval_settings }

      let(:draft_article) do
        create_article(
          title: 'Draft helper',
          description: '<p>x</p>',
          status: draft_key,
          art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
          user_id: @user.id,
          folder_id: folder.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          source: Solution::Article.sources[:generative_ai]
        )
      end

      let(:published_article) do
        create_article(
          title: 'Published helper',
          description: '<p>x</p>',
          status: published_key,
          art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
          user_id: @user.id,
          folder_id: folder.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          source: Solution::Article.sources[:generative_ai]
        )
      end

      describe '#status_set_to_published?' do
        it 'is true when params[:status] is published' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(status: published_key)
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          expect(controller.send(:status_set_to_published?)).to be(true)
        end

        it 'is true when nested articles_v2 status is published and top-level status is absent' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { status: published_key })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          expect(controller.send(:status_set_to_published?)).to be(true)
        end

        it 'is false when status is draft' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { status: draft_key })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          expect(controller.send(:status_set_to_published?)).to be(false)
        end

        it 'is false when status is absent' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { title: 'x' })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          expect(controller.send(:status_set_to_published?)).to be(false)
        end
      end

      describe '#not_already_published?' do
        it 'is true when @item.status is draft' do
          controller.instance_variable_set(:@item, draft_article)
          expect(controller.send(:not_already_published?)).to be(true)
        end

        it 'is false when @item.status is published (compared with .to_s)' do
          controller.instance_variable_set(:@item, published_article)
          expect(controller.send(:not_already_published?)).to be(false)
        end
      end

      describe '#publishing_action?' do
        it 'is true when status param is published and article is draft' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { status: published_key })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          controller.instance_variable_set(:@item, draft_article)
          expect(controller.send(:publishing_action?)).to be(true)
        end

        it 'is false when status param is published and article is already published (status.to_s)' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { status: published_key })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          controller.instance_variable_set(:@item, published_article)
          expect(controller.send(:publishing_action?)).to be(false)
        end

        it 'is false when status param is not published' do
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(articles_v2: { status: draft_key })
          )
          allow(controller).to receive(:cname).and_return(:articles_v2)
          controller.instance_variable_set(:@item, draft_article)
          expect(controller.send(:publishing_action?)).to be(false)
        end
      end
    end
  end
end
