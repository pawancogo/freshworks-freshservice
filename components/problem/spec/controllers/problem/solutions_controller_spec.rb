# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/problem/spec/helpers/problem/solutions_helper.rb')

RSpec.describe Problem::SolutionsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include GroupHelper
  include RolesHelper
  include SolutionsHelper
  include Itil::ProblemHelper
  include Problem::SolutionsHelper
  include WorkspacesHelper
  include WorkspaceHelper

  def wrap_cname(params = {})
    { solution: params }
  end

  before(:each) do
    setup
    stub_private_api
  end

  before_all do
    @permanent = Solution::Category::TYPE_KEYS_BY_TOKEN[:permanent]
    @workaround = Solution::Category::TYPE_KEYS_BY_TOKEN[:workaround]
  end

  let(:problem) { create_problem }

  let(:user) { add_test_agent(@account) }

  let(:perm_article) { create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent) }

  let(:work_article) { create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround) }

  describe '#index, #update' do
    context 'private' do
      context '#feature' do
        context 'itil feature verification' do
          before(:each) do
            @test_obj = create_problem
            allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
          end

          it 'should fail feature is not present - index' do
            get :index, controller_params(index_cntr_params(@test_obj))
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)
          end

          it 'should fail when feature is not present - link solution' do
            put :update, construct_params(cntr_params(@test_obj, perm_article), update_params)
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)

            put :update, construct_params(cntr_params(@test_obj, work_article), update_params)
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)
          end

          it 'should fail when feature is not present - unlink solution' do
            put :update, construct_params(cntr_params(@test_obj, perm_article), update_params('unlink'))
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)

            put :update, construct_params(cntr_params(@test_obj, work_article), update_params('unlink'))
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)
          end

        end
      end
    end
  end

  describe '#index' do
    context 'private' do
      context 'no module permission' do
        before(:each) do
          custom_role = create_role({ name: 'Restricted problem role2',
            privilege_list: user.abilities - [:view_problems, :create_problems, :edit_problems] })
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
            privileges: custom_role.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end

        it 'should verify item has permission to list' do
          get :index, controller_params(index_cntr_params(problem))
          expect(response).to have_http_status(403)
        end
      end

      context 'fetch associated articles' do
        before(:each) do
          @test_obj = create_problem
        end

        it 'should fail for invalid index params' do
          get :index, controller_params(invalid_index_cntr_params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should get empty solution articles for new problem' do
          # Fetch articles
          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([], :private_problem_association, :articles))
        end

        it 'should get attached permanent solution article' do
          # Associate perm article
          @test_obj.problem_articles.create(article_id: perm_article.id)

          # Fetch articles
          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm_article], :private_problem_association, :articles))
        end

        it 'should get attached workaround solution article' do
          # Associate workaround article
          @test_obj.problem_articles.create(article_id: work_article.id)

          # Fetch articles
          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([work_article], :private_problem_association, :articles))
        end

        it 'should get all attached solution articles' do
          # Associate articles
          @test_obj.problem_articles.create(article_id: perm_article.id)
          @test_obj.problem_articles.create(article_id: work_article.id)

          # Fetch articles
          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm_article, work_article], :private_problem_association, :articles))
        end

        it 'should get all attached permanent solution articles' do
          perm = create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent)
          work = create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround)
          @test_obj.problem_articles.create(article_id: perm.id)
          @test_obj.problem_articles.create(article_id: work.id)
          # Change type from workaround to permanent
          user.make_current
          work.art_type = @permanent
          work.save

          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm, work], :private_problem_association, :articles))
        end

        it 'should get all attached workaround solution articles' do
          perm = create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent)
          work = create_article(folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround)
          @test_obj.problem_articles.create(article_id: perm.id)
          @test_obj.problem_articles.create(article_id: work.id)
          # Change type from permanent to workaround
          user.make_current
          perm.art_type = @workaround
          perm.save

          get :index, controller_params(index_cntr_params(@test_obj))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm, work], :private_problem_association, :articles))
        end

      end
    end
  end

  describe '#update' do
    context 'private' do
      context 'should verify update response data with' do
        it 'invalid controller params' do
          put :update, construct_params(invalid_cntr_params, update_params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

          put :update, construct_params(invalid_cntr_params, update_params('unlink'))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'invalid problem id - (type)' do
          put :update, construct_params(cntr_params(problem, perm_article), update_params('invalid_type_link'))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

          put :update, construct_params(cntr_params(problem, perm_article), invalid_update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'permission cases' do
        context 'no view solution module permission' do
          before(:each) do
            custom_role = create_role({ name: 'Restricted problem role1',
              privilege_list: user.abilities - [:view_solutions] })
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
              privileges: custom_role.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          end

          it 'should verify item has permission to link solution' do
            test_obj = create_problem
            put :update, construct_params(cntr_params(test_obj, perm_article), update_params)
            expect(response).to have_http_status(403)
          ensure
            test_obj.destroy
          end
        end

        context 'no module permission' do
          before(:each) do
            custom_role = create_role({ name: 'Restricted problem role2',
              privilege_list: user.abilities - [:view_problems, :create_problems, :edit_problems] })
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
              privileges: custom_role.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          end

          it 'should verify item has permission to link solution' do
            put :update, construct_params(cntr_params(problem, perm_article), update_params)
            expect(response).to have_http_status(403)
          end

          it 'should verify item has permission to unlink solution' do
            put :update, construct_params(cntr_params(problem, perm_article), update_params('unlink'))
            expect(response).to have_http_status(403)
          end
        end

        context 'view module permission' do
          before(:each) do
            custom_role = create_role({ name: 'Restricted problem role3',
              privilege_list: user.abilities - [:create_problems, :edit_problems] })
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
              privileges: custom_role.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          end

          it 'should verify item has permission to link solution' do
            put :update, construct_params(cntr_params(problem, perm_article), update_params)
            expect(response).to have_http_status(403)
          end

          it 'should verify item has permission to unlink solution' do
            put :update, construct_params(cntr_params(problem, perm_article), update_params('unlink'))
            expect(response).to have_http_status(403)
          end
        end
      end

      context '#link solution' do
        before(:each) do
          @test_obj = create_problem
        end

        it 'should be able to link permanent solution' do
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(perm_article, :private_problem_association, :article))

          # Should fail if we try to attach already attached article type again
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should be able to link workaround solution' do
          put :update, construct_params(cntr_params(@test_obj, work_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(work_article, :private_problem_association, :article))

          # Should fail if we try to attach already attached article type again
          put :update, construct_params(cntr_params(@test_obj, work_article), update_params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should be able to link permanent and workaround solution' do
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(perm_article, :private_problem_association, :article))

          put :update, construct_params(cntr_params(@test_obj, work_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(work_article, :private_problem_association, :article))
        end

      end

      context '#unlink solution' do
        before(:each) do
          @test_obj = create_problem
        end

        it 'should be able to unlink permanent solution' do
          # unlink
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params('unlink'))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }  # link
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(perm_article, :private_problem_association, :article))

          # unlink
          put :update, construct_params(cntr_params(@test_obj, perm_article), update_params('unlink'))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should be able to unlink workaround solution' do
          # unlink
          put :update, construct_params(cntr_params(@test_obj, work_article), update_params('unlink'))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }  # link
          put :update, construct_params(cntr_params(@test_obj, work_article), update_params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp(work_article, :private_problem_association, :article))

          # unlink
          put :update, construct_params(cntr_params(@test_obj, work_article), update_params('unlink'))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

      end
    end
  end

  describe '#search_solution' do
    context 'private' do
      context '#search solutions' do
        context 'invalid scenarios' do
          it 'should fail to search if invalid param is passed' do
            get :search_solution, controller_params(invalid_search_param(problem))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should fail to search if invalid article_type is passed' do
            get :search_solution, controller_params(default_search_cntr_params(problem, 4))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            get :search_solution, controller_params(default_search_cntr_params(problem, '4'))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should fail to search if invalid article_type is passed' do
            get :search_solution, controller_params(search_cntr_params(problem, 'a'))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should fail to search if invalid keys passed' do
            get :search_solution, controller_params(invalid_search_param(problem))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            allow_any_instance_of(Account).to receive(:kbase_multilingual_enabled?).and_return(false)
            get :search_solution, controller_params(invalid_search_param(problem))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            allow_any_instance_of(Account).to receive(:kbase_multilingual_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
            get :search_solution, controller_params(invalid_search_param(problem))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should fail if unsupported lang param passed' do
            test_obj = create_problem
            enable_kbase_multilingual_feature
            get :search_solution, controller_params(def_lang_params(test_obj, @workaround, 'abc'))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            disable_kbase_multilingual_feature
            test_obj.destroy
          end
        end

        it 'should fetch solutions based on problem subject' do
          title = Faker::Lorem.words(number: 4).join(' ')
          test_obj = create_problem({ subject: title })
          perm = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([perm])
          get :search_solution, controller_params(default_search_cntr_params(test_obj, @permanent))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm], :private_search_index, nil))
        ensure
          perm.destroy
          test_obj.destroy
        end

        it 'should fetch solutions based on problem description' do
          title = Faker::Lorem.words(number: 4).join(' ')
          test_obj = create_problem({ description: title })
          perm = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])

          get :search_solution, controller_params(default_search_cntr_params(test_obj, @permanent))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([], :private_search_index, nil))
        ensure
          perm.destroy
          test_obj.destroy
        end

        it 'should fetch solutions based on internal search' do
          test_obj = create_problem({ description: '' })
          title = Faker::Lorem.words(number: 4).join(' ')
          workaround = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
          allow_any_instance_of(Account).to receive(:kbase_multilingual_enabled?).and_return(false)
          get :search_solution, controller_params(default_search_cntr_params(test_obj, @workaround))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          workaround.destroy
          test_obj.destroy
        end

        it 'should be able to search for permanent/workaround solution' do
          title = Faker::Lorem.words(number: 4).join(' ')
          test_obj = create_problem
          perm = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @permanent)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([perm])

          get :search_solution, controller_params(search_cntr_params(test_obj, title.first(5), @permanent))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([perm], :private_search_index, nil))

          title = Faker::Lorem.words(number: 4).join(' ')
          workaround = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([workaround])

          get :search_solution, controller_params(search_cntr_params(test_obj, title.first(5), @workaround))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(json_resp([workaround], :private_search_index, nil))
        ensure
          perm.destroy
          workaround.destroy
          test_obj.destroy
        end

        it 'should fetch solutions based on internal search with lang feature' do
          test_obj = create_problem({ description: '' })
          title = Faker::Lorem.words(number: 4).join(' ')
          workaround = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([workaround])
          enable_kbase_multilingual_feature
          get :search_solution, controller_params(def_lang_params(test_obj, @workaround))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          disable_kbase_multilingual_feature
          workaround.destroy
          test_obj.destroy
        end

        context 'esm workspace' do
          before do
            allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)

            ws_role = create_role({ privilege_list: [:edit_problems, :view_problems] })
            @accessible_workspace, @inaccessible_workspace = create_workspaces({template_type: 1}), create_workspaces
            @another_accessible_workspace = create_workspaces
            ws_info = {
              workspace_info: [
                { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ws_role.id }] }
              ]
            }
            @esm_agent = add_test_esm_agent(@account, ws_info)
          end

          it 'should not fetch solutions when problem belongs to inaccessible workspace' do
            test_obj = create_problem({ workspace_id: @accessible_workspace.display_id })
            # Use update_column so the problem is actually in the inaccessible workspace (update + strong_params may not persist workspace_id)
            test_obj.update_column(:workspace_id, @inaccessible_workspace.display_id)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')

            get :search_solution, controller_params(def_ws_params(test_obj, @workaround, @accessible_workspace.display_id))
            expect(response).to have_http_status(403)
          ensure
            test_obj&.destroy
          end

          it 'should fetch related solutions only when problem belongs to accessible workspace' do
            test_obj = create_problem({ workspace_id: @accessible_workspace.display_id })
            title = Faker::Lorem.words(number: 4).join(' ')
            workaround = create_article(title: title, folder_id: create_folder(category_id: create_category.id).id, art_type: @workaround, workspace_id: @accessible_workspace.display_id)

            # case 1
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([workaround])
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            get :search_solution, controller_params(def_ws_params(test_obj, @workaround, @accessible_workspace.display_id))
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to be_eql(json_resp([workaround], :private_search_index, nil))

            # case 2
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            get :search_solution, controller_params(def_ws_params(test_obj, @workaround, @accessible_workspace.display_id))
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to be_eql(json_resp([], :private_search_index, nil))

            test_obj1 = create_problem({ description: '', workspace_id: @accessible_workspace.display_id })

            # case 3
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            get :search_solution, controller_params(def_ws_params(test_obj1, @permanent, @accessible_workspace.display_id))
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            workaround.destroy
            test_obj.destroy
            test_obj1.destroy
          end

          it 'should fail if agent searches solutions belonging to inaccessible workspace' do
            test_obj = create_problem(workspace_id: @accessible_workspace.display_id, owner_id: @esm_agent.id)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            get :search_solution, controller_params(def_ws_params(test_obj, @workaround, @inaccessible_workspace.display_id))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            test_obj.destroy
          end
        end
      end
    end
  end

  describe 'update parent association updated_at' do
    before(:each) do
      @perm_article = create_article(
          title: Faker::Lorem.sentence(word_count: 4),
          description: Faker::Lorem.sentence(word_count: 10),
                  folder_id: 1,
                  user_id: @agent.id,
                  art_type: 2, status: 1)
      @test_obj = create_problem
      @test_obj.updated_at = Time.zone.now - 1.day
      @test_obj.save
    end
    it 'should be able to link permanent solution and update updated_at of problem' do
      updated_at = @test_obj.updated_at
      put :update, construct_params(cntr_params(@test_obj, @perm_article), update_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@test_obj.reload.updated_at).not_to eql(updated_at)
    end

    it 'should be able to unlink permanent solution and update updated_at of problem' do
      put :update, construct_params(cntr_params(@test_obj, @perm_article), update_params)
      @test_obj.updated_at = Time.zone.now - 1.day
      @test_obj.save
      updated_at = @test_obj.updated_at
      put :update, construct_params(cntr_params(@test_obj, @perm_article), update_params('unlink'))
      expect(@test_obj.reload.updated_at).not_to eql(updated_at)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end
end
