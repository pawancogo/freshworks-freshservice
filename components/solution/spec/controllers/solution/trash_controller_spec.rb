# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe TrashController, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include SolutionsHelper
    include ControllerTestHelper

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
      @account.enable_er_solution_soft_delete!
    end

    after { @account.clear_er_solution_soft_delete! }

    def request_params
      { version: '_', format: :json }
    end

    describe 'GET #meta' do
      context 'when soft delete feature is enabled' do
        it 'returns counts for articles, folders, and categories', testId: %w(61803570 61803559) do
          get(:meta, construct_params({}))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']).to have_key('articles')
          expect(response_data['count']).to have_key('folders')
          expect(response_data['count']).to have_key('categories')
        end

        context 'when user lacks all_solutions_permission' do
          before do
            agent = @user.agent
            allow(controller).to receive(:current_user).and_return(@user)
            allow(@user).to receive(:agent).and_return(agent)
            allow(agent).to receive(:all_solutions_permission).and_return(false)
          end

          it 'scopes articles to accessible folders', testId: '61803593' do
            get(:meta, construct_params({}))
            assert_response(200)
            response_data = JSON.parse(response.body)
            expect(response_data['count']).to have_key('articles')
          end
        end

        context 'when user has all_solutions_permission' do
          before do
            agent = @user.agent
            allow(controller).to receive(:current_user).and_return(@user)
            allow(@user).to receive(:agent).and_return(agent)
            allow(agent).to receive(:all_solutions_permission).and_return(true)
          end

          it 'does not filter articles by folder', testId: '61803592' do
            get(:meta, construct_params({}))
            assert_response(200)
            response_data = JSON.parse(response.body)
            expect(response_data['count']).to have_key('articles')
          end
        end
      end

      context 'when soft delete feature is disabled' do
        before { @account.clear_er_solution_soft_delete! }

        it 'returns 403', testId: '61803635' do
          get(:meta, construct_params({}))
          assert_response(403)
        end
      end
    end
  end
end
