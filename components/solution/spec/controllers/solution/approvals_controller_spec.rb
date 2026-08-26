require_relative '../../spec_helper'

module Solution
  RSpec.describe ApprovalsController, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(::UsersTestHelper)
    before do
      setup
      stub_private_api
    end
    def request_params
      { :version => "_", :format => :json }
    end
    def create_a_folder(opts = {})
      folder = Solution::Folder.new
      folder.name = SecureRandom.hex
      folder.description = "Approval Testing"
      folder.visibility = 1
      folder.category = Solution::Category.last
      folder.account = @account
      folder.approval_settings = { :approver_ids => ((opts[:approver_ids] or [@agent.id, @account.agents.first.user_id])), :approval_type => ((opts[:approval_type] or 1)) }
      folder.save
      folder
    end
    def create_an_article(fold = nil, opts = {})
        (@agent.make_current
        article = Solution::Article.new
        article.title = Faker::Name.name
        article.description = Faker::Lorem.sentence
        article.status = (opts[:status] or 1)
        article.user = @agent
        article.folder = (fold or create_a_folder)
        article.account = @account
        article.save!
        article)
      ensure
        User.reset_current
    end
    def send_for_approval(article)
        (@agent.make_current
        approval_settings = article.folder.approval_settings
        if approval_settings then
          approval_type = approval_settings[:approval_type]
          valid_approver_ids = (@account.agents_from_cache.map(&:user_id) & approval_settings[:approver_ids])
          valid_approver_ids.each do |member_id|
            create_approval(article, member_id, approval_type)
          end
        end)
      ensure
        User.reset_current
    end
    def create_approval(article, member_id, approval_type)
      approval = article.approvals.build
      approval.user_id = @agent.id
      approval.member_id = member_id
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      approval.approval_type = approval_type
      approval.save!
      approval
    end
    it("approve an article without feature") do
      disable_approvals_feature
      article = create_an_article
      send_for_approval(article)
      put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
      assert_response(403)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("The Solution Approvals feature(s) is/are not supported in your plan. Please upgrade your account to use it.").to(eq(response_data[:message]))
    end
    it("approve an article with extra field") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id, :status => 2))
        assert_response(400)
        response_data = parse_response(response.body).deep_symbolize_keys
        expect("status").to(eq(response_data[:errors][0][:field]))
        expect("Unexpected/invalid field in request").to(eq(response_data[:errors][0][:message])))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article with approval status cancelled") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 3, :article_id => article.id))
        assert_response(400)
        result = parse_response(@response.body).deep_symbolize_keys
        expect("It should be one of these values: '0,1,2'").to(eq(result[:errors][0][:message])))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article with invalid approval status") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 32, :article_id => article.id))
        assert_response(400)
        result = parse_response(@response.body).deep_symbolize_keys
        expect("It should be one of these values: '0,1,2'").to(eq(result[:errors][0][:message])))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
        assert_response(204))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an unavailable approval") do
      begin
        (enable_approvals_feature
        put(:update, construct_params(:id => 999999, :approval_status => 1, :article_id => 999))
        assert_response(404))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article by invalid user") do
      begin
        (agent = add_test_agent(@account).id
        enable_approvals_feature
        folder = create_a_folder(:approver_ids => ([agent]))
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:update, construct_params(:id => article.approvals.first.id, :approval_status => 1, :article_id => article.id))
        assert_response(403)
        result = parse_response(@response.body)
        match_json(request_error_pattern(:not_owner_of_approval)))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article with approval type everyone") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approver_ids => ([@agent.id]))
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
        assert_response(204)
        expect(1).to(eq(article.reload.approval_status)))
      ensure
        disable_approvals_feature
      end
    end

    it 'keeps article status In Review when no approver has approved yet, folder is all approvers (everyone) TC-61823925' do
      begin
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        second_approver = add_test_agent(@account)
        folder = create_a_folder(
          approver_ids: [@agent.id, second_approver.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        expect(article.approvals.size).to eq(2)
        expect(article.approvals).to all(have_attributes(
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        ))
      ensure
        disable_approvals_feature
      end
    end

    it 'keeps article status In Review when only some approvers have approved, folder is all approvers (everyone) TC-61823925' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        second_approver = add_test_agent(@account)
        folder = create_a_folder(
          approver_ids: [@agent.id, second_approver.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        first_approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: first_approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect(article.approvals.find_by!(member_id: second_approver.id).approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to approved after the last approver approves when approval type is everyone (all approvers) TC-61823924' do
      begin
        # After the first request, a session cookie can be set; a second private-API +web_request?+ would run CSRF
        # verification and fail the next +put+ with the same +access_denied+ body as a privilege check.
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)

        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        second_approver = add_test_agent(@account)
        folder = create_a_folder(
          approver_ids: [@agent.id, second_approver.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        first_approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(id: first_approval.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], article_id: article.id))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])

        allow(controller).to receive(:check_privilege).and_return(true)
        second_approver.make_current
        allow(controller).to receive(:api_current_user).and_return(second_approver)
        allow(controller).to receive(:current_user).and_return(second_approver)

        second_approval = article.approvals.find_by!(member_id: second_approver.id)
        put(:update, construct_params(id: second_approval.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], article_id: article.id))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to Approved when an approver approves, folder is anyone (single approver) TC-61823926' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        folder = create_a_folder(
          approver_ids: [@agent.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to Approved when any one approver approves, folder is anyone (multiple approvers) TC-61823926' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        second_approver = add_test_agent(@account)
        folder = create_a_folder(
          approver_ids: [@agent.id, second_approver.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        first_approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: first_approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        # Other approvers' rows are moved out of requested (e.g. peer_responded) when anyone completes the set.
        expect(article.approvals.find_by!(member_id: second_approver.id).approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to Edits Suggested when an approver rejects, folder is all approvers (everyone, single approver) TC-61823927' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        folder = create_a_folder(
          approver_ids: [@agent.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected],
          remark: 'needs changes',
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:edits_suggested])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to Edits Suggested when any approver rejects, folder is all approvers (everyone, multiple approvers) TC-61823927' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        second_approver = add_test_agent(@account)
        folder = create_a_folder(
          approver_ids: [@agent.id, second_approver.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        first_approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: first_approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected],
          remark: 'needs changes',
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:edits_suggested])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      ensure
        disable_approvals_feature
      end
    end

    it 'sets article status to Edits Suggested when an approver rejects, folder is anyone (single approver) TC-61823928' do
      begin
        allow(controller).to receive(:csrf_check_reqd?).and_return(false)
        enable_approvals_feature
        allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)

        folder = create_a_folder(
          approver_ids: [@agent.id],
          approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone]
        )
        article = create_an_article(folder, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review])
        send_for_approval(article)

        approval = article.approvals.find_by!(member_id: @agent.id)
        put(:update, construct_params(
          id: approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected],
          remark: 'needs changes',
          article_id: article.id
        ))
        assert_response(204)
        article.reload
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:edits_suggested])
        expect(article.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      ensure
        disable_approvals_feature
      end
    end

    it("approve an article with approval type anyone") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approval_type => 2)
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
        assert_response(204)
        expect(1).to(eq(article.reload.approval_status)))
      ensure
        disable_approvals_feature
      end
    end
    it("approve an article approval already responded") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approver_ids => ([@agent.id]))
        article = create_an_article(folder)
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
        assert_response(204)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 1, :article_id => article.id))
        assert_response(403)
        match_json(request_error_pattern(:approval_already_responded)))
      ensure
        disable_approvals_feature
      end
    end
    it("reject an article without remark") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 2, :article_id => article.id))
        assert_response(400)
        result = parse_response(@response.body).deep_symbolize_keys
        expect("remark").to(eq(result[:errors][0][:field]))
        expect("This field cannot be empty").to(eq(result[:errors][0][:message])))
      ensure
        disable_approvals_feature
      end
    end
    it("reject an article") do
      begin
        (enable_approvals_feature
        article = create_an_article
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.last.id, :approval_status => 2, :remark => "rejecting article", :article_id => article.id))
        assert_response(204)
        expect(2).to(eq(article.reload.approval_status))
        expect(article.approvals.last.remark[0].include?("rejecting article")).to(eq(true)))
      ensure
        disable_approvals_feature
      end
    end
    it("reject an article by invalid user") do
      begin
        (agent = add_test_agent(@account).id
        enable_approvals_feature
        folder = create_a_folder(:approver_ids => ([agent]))
        article = create_an_article(folder)
        send_for_approval(article)
        put(:update, construct_params(:id => article.approvals.first.id, :approval_status => 2, :remark => "rejecting article", :article_id => article.id))
        assert_response(403)
        match_json(request_error_pattern(:not_owner_of_approval)))
      ensure
        disable_approvals_feature
      end
    end
    it("reject an article with approval type everyone") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approver_ids => ([@agent.id]))
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:update, construct_params(:id => article.approvals.last.id, :approval_status => 2, :remark => "rejecting article", :article_id => article.id))
        assert_response(204)
        expect(2).to(eq(article.reload.approval_status))
        expect(article.approvals.last.remark[0].include?("rejecting article")).to(eq(true))
        expect(2).to(eq(article.approvals.last.approval_status)))
      ensure
        disable_approvals_feature
      end
    end
    it("approve and publish an article without feature") do
      disable_approvals_feature
      article = create_an_article
      send_for_approval(article)
      patch(:approve_and_publish, construct_params(:id => article.approvals.last.id, :article_id => article.id))
      assert_response(403)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("The Solution Approvals feature(s) is/are not supported in your plan. Please upgrade your account to use it.").to(eq(response_data[:message]))
    end
    it("approve and publish an article") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approval_type => 2)
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:approve_and_publish, construct_params(:id => article.approvals.last.id, :article_id => article.id))
        assert_response(204)
        article.reload.published?)
      ensure
        disable_approvals_feature
      end
    end
    it("approve and publish peer should responded when approval type everyone") do
      begin
        (enable_approvals_feature
        folder = create_a_folder(:approval_type => 2)
        article = create_an_article(folder)
        send_for_approval(article)
        patch(:approve_and_publish, construct_params(:id => article.approvals.last.id, :article_id => article.id))
        assert_response(204)
        article.reload.published?
        expect((article.approvals.map(&:approval_status) - [1, 5])).to(eq([])))
      ensure
        disable_approvals_feature
      end
    end
  end
end
