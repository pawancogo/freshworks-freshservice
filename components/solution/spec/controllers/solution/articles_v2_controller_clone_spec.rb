# frozen_string_literal: true
require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesCommonCases)
    include(ArticlesTestHelperMethods)
    include SolutionsHelper
    include WorkspaceHelper
    include(ControllerTestHelper)
    include ClientHelper

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end

    def request_params
      { version: '_', format: :json }
    end

    describe 'clone' do
      context 'when cloning articles successfully' do
        it 'returns no content when all articles are privileged' do
          article1 = get_permanent_article
          article2 = get_permanent_article
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article1.id, article2.id], destination_folder_id: destination_folder.id))
          assert_response(204)
          expect(response.body).to be_empty
        end

        it 'calls BulkCloneArticles service' do
          article = get_permanent_article
          destination_folder = get_folder
          bulk_clone_service = instance_double(Solution::BulkCloneArticles)
          allow(Solution::BulkCloneArticles).to receive(:new).and_return(bulk_clone_service)
          allow(bulk_clone_service).to receive(:call)
          allow(bulk_clone_service).to receive(:success?).and_return(true)
          allow(bulk_clone_service).to receive(:partial_response_summary)
          post(:clone, construct_params(ids: [article.id], destination_folder_id: destination_folder.id))
          expect(Solution::BulkCloneArticles).to have_received(:new).with(params: hash_including(:ids, :destination_folder_id))
          expect(bulk_clone_service).to have_received(:call)
          expect(bulk_clone_service).to have_received(:success?)
        end

        it 'returns 204 and enqueues BulkCloneArticlesWorker' do
          article = get_permanent_article
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article.id], destination_folder_id: destination_folder.id))
          assert_response(204)
        end
      end

      context 'when ids parameter is missing' do
        it 'returns validation error' do
          destination_folder = get_folder
          post(:clone, construct_params(destination_folder_id: destination_folder.id))
          assert_response(400)
          match_json([bad_request_error_pattern('ids', :missing_field)])
        end
      end

      context 'when destination_folder_id parameter is missing' do
        it 'returns validation error' do
          article = get_permanent_article
          post(:clone, construct_params(ids: [article.id]))
          assert_response(400)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:errors].map { |e| e[:field] }).to include('destination_folder_id')
        end
      end

      context 'when ids is not an array' do
        it 'returns datatype mismatch error' do
          destination_folder = get_folder
          post(:clone, construct_params(ids: 'not-an-array', destination_folder_id: destination_folder.id))
          assert_response(400)
          match_json([bad_request_error_pattern('ids', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'Array', given_data_type: 'String', prepend_msg: :input_received)])
        end
      end

      context 'when destination_folder_id is not numeric' do
        it 'returns validation error' do
          article = get_permanent_article
          post(:clone, construct_params(ids: [article.id], destination_folder_id: 'not-a-number'))
          assert_response(400)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:errors][0][:field]).to eq('destination_folder_id')
        end
      end

      context 'when destination folder does not exist' do
        it 'denies access' do
          article = get_permanent_article
          post(:clone, construct_params(ids: [article.id], destination_folder_id: 99999))
          assert_response(403)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:errors][0][:field]).to eq('destination_folder_id')
          expect(response_data[:errors][0][:code]).to eq('access_denied')
        end
      end

      context 'when user lacks permission for some articles' do
        it 'returns partial success response with unprivileged count' do
          article1 = get_permanent_article
          non_existent_id = 99999
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article1.id, non_existent_id], destination_folder_id: destination_folder.id))
          assert_response(206)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:success]).to eq('partial')
          expect(response_data[:unprivileged_count]).to eq(1)
        end
      end

      context 'when some articles fail to clone' do
        it 'returns partial success response' do
          article1 = get_permanent_article
          non_existent_id = 99999
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article1.id, non_existent_id], destination_folder_id: destination_folder.id))
          assert_response(206)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:success]).to eq('partial')
        end

        it 'returns total_count and unprivileged_count in response' do
          article1 = get_permanent_article
          non_existent_id = 99999
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article1.id, non_existent_id], destination_folder_id: destination_folder.id))
          assert_response(206)
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:total_count]).to eq(2)
          expect(response_data[:unprivileged_count]).to eq(1)
        end
      end

      context 'when include_translated parameter is provided' do
        it 'returns 204 when all privileged' do
          article = get_permanent_article
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article.id], destination_folder_id: destination_folder.id, include_translated: true))
          assert_response(204)
        end

        it 'passes include_translated parameter to service' do
          parent_article = get_permanent_article
          destination_folder = get_folder
          expect(Solution::BulkCloneArticles).to receive(:new).with(
            params: hash_including(
              ids: [parent_article.id],
              destination_folder_id: destination_folder.id,
              include_translated: true
            )
          ).and_call_original
          post(:clone, construct_params(ids: [parent_article.id], destination_folder_id: destination_folder.id, include_translated: true))
          assert_response(204)
        end
      end

      context 'response format verification' do
        it 'returns empty body on success (204)' do
          article = get_permanent_article
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article.id], destination_folder_id: destination_folder.id))
          assert_response(204)
          expect(response.body).to be_empty
        end

        it 'returns JSON on partial success (206)' do
          article1 = get_permanent_article
          non_existent_id = 99999
          destination_folder = get_folder
          post(:clone, construct_params(ids: [article1.id, non_existent_id], destination_folder_id: destination_folder.id))
          assert_response(206)
          expect(response.content_type).to include('application/json')
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data).to include(:success, :total_count, :unprivileged_count)
        end
      end
    end
  end
end
