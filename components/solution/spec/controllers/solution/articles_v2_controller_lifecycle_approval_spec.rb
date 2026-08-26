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

    describe '#send_for_approval' do
      context 'when MEE article lifecycle is enabled and folder approval type is all approvers (everyone) TC-61823922' do
        it 'sets article status to in_review after send for approval' do
          allow(@account).to receive(:features_included?).and_call_original
          allow(@account).to receive(:features_included?).with(:solution_approvals).and_return(true)
          # Controller uses Account.current (may not be the same object as @account after reload/sharding).
          allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

          article = get_draft_article
          folder = article.folder
          folder.approval_settings = {
            approver_ids: [@agent.id],
            approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
          }
          folder.save!

          put(:send_for_approval, construct_params(id: article.id))

          assert_response(:success)
          expect(article.reload.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
          body = parse_response(response.body).deep_symbolize_keys
          expect(body.dig(:article, :status)).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        end
      end

      context 'when MEE article lifecycle is enabled and folder approval type is anyone can approve/reject TC-61823923' do
        it 'sets article status to in_review after send for approval' do
          allow(@account).to receive(:features_included?).and_call_original
          allow(@account).to receive(:features_included?).with(:solution_approvals).and_return(true)
          allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

          article = get_draft_article
          folder = article.folder
          folder.approval_settings = {
            approver_ids: [@agent.id],
            approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone]
          }
          folder.save!

          put(:send_for_approval, construct_params(id: article.id))

          assert_response(:success)
          expect(article.reload.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
          body = parse_response(response.body).deep_symbolize_keys
          expect(body.dig(:article, :status)).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        end
      end
    end
  end
end
