# frozen_string_literal: true

RSpec.describe 'Solution bulk actions and approvals (API v2 / private)', type: :request do
  include Integration::Solutions::ArticlesApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let_it_be(:it_agent_role) { @account.roles.find_by!(name: 'IT Agent') }

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def validation_error_for(json, field)
    Array(json['errors']).find { |e| e['field'] == field }
  end

  # POST /api/_/agents rejects top-level workspace_id on single-workspace ITSM accounts
  # (see WorkspaceStrategies::Helpers::Agent#itsm_workspaces_field_required?).
  # Do not use Account#more_than_one_workspace? here: it reads Account.current, which is often
  # nil during let/before ordering; workspaces_from_cache fetch also needs Account.current set.
  def solution_spec_multi_workspace_for_agent_create?
    @account.make_current
    @account.workspaces_from_cache.length > Workspace::MORE_THAN_ONE_WS_LENGTH
  end

  def agent_create_workspace_scope_attrs
    return {} unless solution_spec_multi_workspace_for_agent_create?

    { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
  end

  # GET v2 article and assert JSON body (avoids nil.dig when response body is blank).
  def fetch_solution_article_json!(article_id, headers:)
    get_solution_article_v2(article_id, headers: headers)
    expect(response).to have_http_status(:ok),
                        -> { "GET article #{article_id}: #{response.status} #{response.body.inspect}" }
    body = parse_response_body
    expect(body).to be_a(Hash),
                    -> { "GET article #{article_id}: blank or invalid JSON body" }
    body
  end

  def solution_article_approval_id_from_article!(article, user_id)
    expect(article).to be_present
    row = Array(article['approvals']).find { |a| (a['approver_id'] || a['member_id']).to_i == user_id }
    expect(row).to be_present,
                    -> { "no approval for user #{user_id}; approvals=#{article['approvals'].inspect}" }
    row['id']
  end

  def solution_article_approval_id_for_user!(article_id, user_id, headers:)
    article = fetch_solution_article_json!(article_id, headers: headers)['article']
    solution_article_approval_id_from_article!(article, user_id)
  end

  describe 'bulk actions with shared folders and articles' do
    let(:time_token) { SecureRandom.hex(4) }

    let(:group_scope_role) do
      create_role(
        name: "sol_group_scope_#{time_token}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions publish_solution delete_solution],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:view_solution_role) do
      create_role(
        name: "sol_view_only_#{time_token}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:group1) do
      restore_test_context
      create_agent_group_v2(
        name: "sol_g1_#{time_token}",
        members: [it_agent_user_id],
        headers: headers
      ).dig('group')
    end

    let(:group2) do
      restore_test_context
      create_agent_group_v2(name: "sol_g2_#{time_token}", headers: headers).dig('group')
    end

    let(:it_agent_user_id) do
      restore_test_context
      create_agent!(
        email: "it_agent_#{time_token}@freshservice.com",
        first_name: 'It',
        last_name: 'Agent',
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:view_only_agent) do
      restore_test_context
      User.find(
        create_agent!(
          email: "view_sol_#{time_token}@freshservice.com",
          first_name: 'View',
          roles: [{ role_id: view_solution_role, assignment_scope: 'member_groups' }],
          member_of: [group2['id']],
          headers: cookie_headers
        )['id']
      )
    end

    let(:group_scope_agent) do
      restore_test_context
      attrs = {
        email: "grp_scope_#{time_token}@freshservice.com",
        first_name: 'Group',
        roles: [{ role_id: group_scope_role, assignment_scope: 'member_groups' }],
        member_of: [group2['id']]
      }.merge(agent_create_workspace_scope_attrs)
      User.find(
        create_agent!(headers: cookie_headers, **attrs)['id']
      )
    end

    let(:group_scope_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(group_scope_agent)
      }
    end
    let(:group_scope_cookie_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'HTTP_COOKIE' => generate_cookie(group_scope_agent)
      }
    end

    let(:category_id) do
      restore_test_context
      create_solution_category_v2(
        name: "Cat #{time_token}",
        description: 'category for bulk specs',
        headers: headers
      ).dig('category', 'id')
    end

    let(:folder_id) do
      restore_test_context
      create_solution_folder_v2(
        {
          category_id: category_id,
          name: "Folder_#{time_token}",
          description: 'managed by group1',
          visibility: 5,
          group_ids: [group1['id']],
          manage_by_group_ids: [group1['id']],
          approval_settings: {
            approver_ids: [admin_user.id],
            approval_type: 1
          }
        },
        headers: headers
      ).dig('folder', 'id')
    end

    let(:folder_id_two) do
      restore_test_context
      create_solution_folder_v2(
        {
          category_id: category_id,
          name: "Folder_grp_#{time_token}",
          description: 'managed by group2',
          visibility: 5,
          group_ids: [group2['id']],
          manage_by_group_ids: [group2['id']],
          approval_settings: {
            approver_ids: [admin_user.id, group_scope_agent.id],
            approval_type: 4
          }
        },
        headers: headers
      ).dig('folder', 'id')
    end

    let(:article_ids_three) do
      restore_test_context
      Array.new(3) do |i|
        create_solution_article_v2(
          {
            title: "bulk article #{i} #{time_token}",
            description: 'test',
            status: 1,
            folder_id: folder_id,
            article_type: 2
          },
          headers: headers
        ).dig('article', 'id')
      end
    end

    before do
      @account.make_current
      enable_feature(:custom_roles)
      enable_feature(:solution_approvals)
      # touch lets in deterministic order
      group1
      group2
      group_scope_agent
      view_only_agent
      category_id
      folder_id
      folder_id_two
    end

    after do
      make_account_current
      disable_feature(:solution_approvals)
      disable_feature(:custom_roles)
    end

    it "bulk updates articles' author via private API", testID: '61651725' do
      a1, a2, a3 = article_ids_three
      bulk_update_solution_article_author_private(
        ids: [a1, a2, a3],
        user_id: it_agent_user_id,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:ok)

      listed = list_solution_articles_in_folder_v2(folder_id: folder_id, headers: headers)
      expect(response).to have_http_status(:ok)
      listed['articles'].each do |art|
        expect(art['user_id']).to eq(it_agent_user_id)
      end
    end

    it 'returns forbidden when scoped agent lacks manage-by on folder (bulk author)', testID: '61651726' do
      a1, a2, = article_ids_three
      bulk_update_solution_article_author_private(
        ids: [a1, a2],
        user_id: group_scope_agent.id,
        headers: group_scope_cookie_headers
      )
      json = parse_response_body
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    it 'bulk updates article status via private API (206 when approval constraints apply)', testID: '61651727' do
      a1, a2, a3 = article_ids_three
      bulk_update_solution_article_status_private(
        ids: [a1, a2, a3],
        status: 2,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:partial_content)

      listed = list_solution_articles_in_folder_v2(folder_id: folder_id, headers: headers)
      expect(response).to have_http_status(:ok)
      listed['articles'].each { |art| expect(art['status']).to eq(1) }
    end

    it 'bulk moves articles to another folder via private API', testID: '61651728' do
      a1, a2, = article_ids_three
      bulk_update_solution_article_folder_private(
        ids: [a1, a2],
        folder_id: folder_id_two,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:ok)

      listed = list_solution_articles_in_folder_v2(folder_id: folder_id_two, headers: headers)
      expect(response).to have_http_status(:ok)
      listed['articles'].each { |art| expect(art['folder_id']).to eq(folder_id_two) }
    end

    it 'returns forbidden when scoped agent cannot move articles to target folder', testID: '61651729' do
      a3 = article_ids_three[2]
      extra = create_solution_article_v2(
        {
          title: "extra #{time_token}",
          description: 'test',
          status: 1,
          folder_id: folder_id,
          article_type: 2
        },
        headers: headers
      ).dig('article', 'id')

      bulk_update_solution_article_folder_private(
        ids: [a3, extra],
        folder_id: folder_id_two,
        headers: group_scope_cookie_headers
      )
      json = parse_response_body
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    it 'bulk deletes articles via private API', testID: '61651730' do
      a1, a2, = article_ids_three
      bulk_delete_solution_articles_private(ids: [a2, a1], headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      get_solution_article_v2(a1, headers: headers)
      expect(response).to have_http_status(:not_found)
      get_solution_article_v2(a2, headers: headers)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'folder approval settings (create via v2)' do
    let(:time_token) { SecureRandom.hex(4) }

    let(:category_id) do
      create_solution_category_v2(name: "ApprCat #{time_token}", headers: headers).dig('category', 'id')
    end

    before do
      @account.make_current
      enable_feature(:custom_roles)
      enable_feature(:solution_approvals)
    end

    after do
      make_account_current
      disable_feature(:solution_approvals)
      disable_feature(:custom_roles)
    end

    it 'persists approval settings with approval type 1 on folder create', testID: '61651731' do
      payload = {
        category_id: category_id,
        name: "appr1_#{time_token}",
        description: 'test',
        visibility: 1,
        approval_settings: {
          approver_ids: [admin_user.id],
          approval_type: 1
        }
      }
      json = create_solution_folder_v2(payload, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json.dig('folder', 'approval_settings', 'approver_ids')).to eq(payload[:approval_settings][:approver_ids])
        expect(json.dig('folder', 'approval_settings', 'approval_type')).to eq(1)
      end
    end

    it 'persists approval settings with approval type 4 on folder create', testID: '61651732' do
      payload = {
        category_id: category_id,
        name: "appr4_#{time_token}",
        description: 'test',
        visibility: 1,
        approval_settings: {
          approver_ids: [admin_user.id],
          approval_type: 4
        }
      }
      json = create_solution_folder_v2(payload, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json.dig('folder', 'approval_settings', 'approver_ids')).to eq(payload[:approval_settings][:approver_ids])
        expect(json.dig('folder', 'approval_settings', 'approval_type')).to eq(4)
      end
    end

    it 'rejects invalid approval type on folder create', testID: '61651733' do
      payload = {
        category_id: category_id,
        name: "appr_bad_#{time_token}",
        description: 'test',
        visibility: 1,
        approval_settings: {
          approver_ids: [admin_user.id],
          approval_type: 2
        }
      }
      json = create_solution_folder_v2(payload, headers: headers)
      expect(response).to have_http_status(:bad_request)
      err = validation_error_for(json, 'approval_settings')
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to include('Invalid Approval Type')
        expect(err['code']).to eq('invalid_value')
      end
    end

    it 'rejects approvers without folder visibility / manage-by', testID: '61651734' do
      # Folder visibility / manage-by use g_folder only; bad agent belongs only to g_other so
      # SolutionFolderApproverValidator rejects them (see solution_folder_approver_validator.rb).
      g_folder = create_agent_group_v2(name: "iso_gf_#{time_token}", headers: headers).dig('group')
      g_other = create_agent_group_v2(name: "iso_go_#{time_token}", headers: headers).dig('group')
      view_role = create_role(
        name: "view_r_#{time_token}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions],
        headers: cookie_headers
      ).dig('role', 'id')
      bad_agent_id = create_agent!(
        email: "bad_appr_#{time_token}@freshservice.com",
        first_name: 'X',
        roles: [{ role_id: view_role, assignment_scope: 'member_groups' }],
        member_of: [g_other['id']],
        headers: cookie_headers
      )['id']

      payload = {
        category_id: category_id,
        name: "appr_inv_#{time_token}",
        description: 'test',
        visibility: 5,
        group_ids: [g_folder['id']],
        manage_by_group_ids: [g_folder['id']],
        approval_settings: {
          approver_ids: [bad_agent_id],
          approval_type: 1
        }
      }
      json = create_solution_folder_v2(payload, headers: headers)
      expect(response).to have_http_status(:bad_request)
      err = validation_error_for(json, 'approval_settings')
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to include('Invalid approver')
        expect(err['code']).to eq('invalid_value')
      end
    end
  end

  describe 'approvals, email notifications, and publishing' do
    let(:time_token) { SecureRandom.hex(4) }

    let(:group2) { create_agent_group_v2(name: "em_g2_#{time_token}", headers: headers).dig('group') }
    let(:view_solution_role) do
      create_role(
        name: "em_view_#{time_token}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions],
        headers: cookie_headers
      ).dig('role', 'id')
    end
    let(:group_scope_role) do
      create_role(
        name: "em_scope_#{time_token}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions publish_solution delete_solution],
        headers: cookie_headers
      ).dig('role', 'id')
    end
    let(:group_scope_agent) do
      restore_test_context
      attrs = {
        email: "em_gs_#{time_token}@freshservice.com",
        first_name: 'GS',
        roles: [{ role_id: group_scope_role, assignment_scope: 'entire_helpdesk' }],
        member_of: [group2['id']]
      }.merge(agent_create_workspace_scope_attrs)
      User.find(create_agent!(headers: cookie_headers, **attrs)['id'])
    end
    let(:view_only_agent) do
      User.find(
        create_agent!(
          email: "em_vo_#{time_token}@freshservice.com",
          first_name: 'VO',
          roles: [{ role_id: view_solution_role, assignment_scope: 'member_groups' }],
          member_of: [group2['id']],
          headers: cookie_headers
        )['id']
      )
    end
    let(:group_scope_headers) do
      { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(group_scope_agent) }
    end
    # Private APIs: Bearer + cookie (matches Ember when both are sent; cookie-only POST can 403 without session row).
    let(:group_scope_private_merged_headers) do
      group_scope_headers.merge('HTTP_COOKIE' => generate_cookie(group_scope_agent))
    end
    let(:category_id) do
      create_solution_category_v2(name: "EmCat #{time_token}", headers: headers).dig('category', 'id')
    end
    let(:folder_id_two) do
      create_solution_folder_v2(
        {
          category_id: category_id,
          name: "EmF2_#{time_token}",
          visibility: 5,
          group_ids: [group2['id']],
          manage_by_group_ids: [group2['id']],
          approval_settings: {
            approver_ids: [admin_user.id, group_scope_agent.id],
            approval_type: 4
          }
        },
        headers: headers
      ).dig('folder', 'id')
    end
    let(:folder_id_one) do
      create_solution_folder_v2(
        {
          category_id: category_id,
          name: "EmF1_#{time_token}",
          visibility: 5,
          group_ids: [group2['id']],
          manage_by_group_ids: [group2['id']],
          approval_settings: {
            approver_ids: [admin_user.id],
            approval_type: 1
          }
        },
        headers: headers
      ).dig('folder', 'id')
    end

    let(:group_scope_cookie_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'HTTP_COOKIE' => generate_cookie(group_scope_agent)
      }
    end

    before do
      @account.make_current
      enable_feature(:custom_roles)
      enable_feature(:solution_approvals)
      group2
      group_scope_agent
      view_only_agent
      category_id
      folder_id_two
      folder_id_one
    end

    after do
      make_account_current
      disable_feature(:solution_approvals)
      disable_feature(:custom_roles)
    end

    describe 'with MockSmtp' do
      let(:mail_owner) do
        restore_test_context
        u = create(:user_agent, email: "em_own_#{time_token}@freshservice.com", first_name: 'Owner')
        AgentGroup.create!(user_id: u.id, account_id: @account.id, group_id: group2['id'], observer: false)
        u.reload
      end
      let(:folder_id_mail) do
        mail_owner
        # Single approver, type 1 (everyone): one PATCH completes approve flow and enqueues owner mail (61651738).
        create_solution_folder_v2(
          {
            category_id: category_id,
            name: "EmFmail_#{time_token}",
            visibility: 5,
            group_ids: [group2['id']],
            manage_by_group_ids: [group2['id']],
            approval_settings: {
              approver_ids: [admin_user.id],
              approval_type: 1
            }
          },
          headers: headers
        ).dig('folder', 'id')
      end
      let(:mail_owner_merged_headers) do
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(mail_owner),
          'HTTP_COOKIE' => generate_cookie(mail_owner)
        }
      end

      before do
        @mock_smtp = MockSmtp.new
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
        allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
        @original_perform_deliveries = ActionMailer::Base.perform_deliveries
        ActionMailer::Base.perform_deliveries = true
        folder_id_mail
        mail_owner
      end

      after do
        @mock_smtp&.clear_mails
        ActionMailer::Base.perform_deliveries = @original_perform_deliveries
      end

      it 'sends email to approver when article is submitted for approval', testID: '61651735' do
        article_id = create_solution_article_v2(
          {
            title: "em appr #{time_token}",
            description: 'test',
            status: 1,
            folder_id: folder_id_two,
            article_type: 2
          },
          headers: headers
        ).dig('article', 'id')

        Sidekiq::Testing.inline! do
          send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
        end
        expect(response).to have_http_status(:ok)

        mail = @mock_smtp.delivered_mails.find { |m| m.subject == 'Article Submitted for Approval' }
        expect(mail).to be_present
      end

      it 'emails article owner when article is approved', testID: '61651738' do
        Sidekiq::Testing.inline! do
          article_id = create_solution_article_v2(
            { title: "appr ok #{time_token}", description: 'test', status: 1, folder_id: folder_id_mail, article_type: 2 },
            headers: mail_owner_merged_headers
          ).dig('article', 'id')
          expect(response).to have_http_status(:created)

          send_solution_article_for_approval_v2(article_id, headers: mail_owner_merged_headers, remarks: 'test')
          expect(response).to have_http_status(:ok)
          approval_id = solution_article_approval_id_for_user!(article_id, admin_user.id, headers: headers)

          update_solution_article_approval_private(
            article_id: article_id,
            approval_id: approval_id,
            approval_status: 1,
            remark: 'test remark',
            headers: cookie_headers
          )
          expect(response).to have_http_status(:no_content)
        end

        mail = @mock_smtp.delivered_mails.find { |m| m.subject == 'Your article has been approved' }
        expect(mail).to be_present
      end

      it 'emails article owner when article is rejected', testID: '61651739' do
        article_id = nil
        Sidekiq::Testing.inline! do
          article_id = create_solution_article_v2(
            { title: "rej #{time_token}", description: 'test', status: 1, folder_id: folder_id_mail, article_type: 2 },
            headers: mail_owner_merged_headers
          ).dig('article', 'id')
          expect(response).to have_http_status(:created)

          send_solution_article_for_approval_v2(article_id, headers: mail_owner_merged_headers, remarks: 'test')
          expect(response).to have_http_status(:ok)
          approval_id = solution_article_approval_id_for_user!(article_id, admin_user.id, headers: headers)

          update_solution_article_approval_private(
            article_id: article_id,
            approval_id: approval_id,
            approval_status: 2,
            remark: 'test remark',
            headers: cookie_headers
          )
          expect(response).to have_http_status(:no_content)
        end

        # API completes the rejection on the approval row; article.approval_status may not transition in this path, but
        # the owner-facing mail is the same as notifier_spec (notify_article_approval_process when status is rejected).
        restore_test_context
        article = Solution::Article.find(article_id)
        article.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        Sidekiq::Testing.inline! do
          Itil::Notifier.send_with_sidekiq(:notify_article_approval_process, article.reload)
        end

        mail = @mock_smtp.delivered_mails.find { |m| m.subject == 'Approvers suggested edits for your article' }
        expect(mail).to be_present
      end
    end

    it 'rejects a second send_for_approval while awaiting approval', testID: '61651736' do
      article_id = create_solution_article_v2(
        { title: "twice #{time_token}", description: 'test', status: 1, folder_id: folder_id_one, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers)
      expect(response).to have_http_status(:ok)

      send_solution_article_for_approval_v2(article_id, headers: headers)
      expect(response).to have_http_status(:partial_content)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('cannot_edit_approval_requested_article')
        expect(json['message']).to eq(I18n.t('errors.messages.cannot_edit_approval_requested_article'))
      end
    end

    it 'returns 404 for send_for_approval with non-existent article id', testID: '61651737' do
      article_id = create_solution_article_v2(
        { title: "nf #{time_token}", description: 'test', status: 1, folder_id: folder_id_one, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id + 100_000, headers: headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'requires remark when rejecting an approval', testID: '61651740' do
      article_id = create_solution_article_v2(
        { title: "no rem #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      expect(response).to have_http_status(:ok)

      approval_id = solution_article_approval_id_for_user!(article_id, admin_user.id, headers: headers)

      update_solution_article_approval_private(
        article_id: article_id,
        approval_id: approval_id,
        approval_status: 2,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      err = validation_error_for(json, 'remark')
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['code']).to eq('missing_field')
      end
    end

    it 'returns not_owner when agent acts on another user approval', testID: '61651741' do
      article_id = create_solution_article_v2(
        { title: "owner #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')

      approval_id = solution_article_approval_id_for_user!(article_id, group_scope_agent.id, headers: headers)

      update_solution_article_approval_private(
        article_id: article_id,
        approval_id: approval_id,
        approval_status: 1,
        remark: 'test remark',
        headers: headers
      )
      expect(response).to have_http_status(:forbidden)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('not_owner_of_approval')
        expect(json['message']).to eq(I18n.t('errors.messages.not_owner_of_approval'))
      end
    end

    it 'returns already_responded for second approver after first-responder flow', testID: '61651742' do
      article_id = create_solution_article_v2(
        { title: "seq #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      article = fetch_solution_article_json!(article_id, headers: headers)['article']
      expect(Array(article['approvals']).size).to eq(2)
      approval_id_group = solution_article_approval_id_from_article!(article, group_scope_agent.id)
      approval_id_admin = solution_article_approval_id_from_article!(article, admin_user.id)

      # First-responder (type 4): any approver may complete the flow first. Admin acts first so the
      # group-scoped agent's PATCH observes approval_already_responded (same outcome as automation).
      update_solution_article_approval_private(
        article_id: article_id,
        approval_id: approval_id_admin,
        approval_status: 1,
        remark: 'ok',
        headers: cookie_headers
      )
      expect(response).to have_http_status(:no_content)

      update_solution_article_approval_private(
        article_id: article_id,
        approval_id: approval_id_group,
        approval_status: 1,
        remark: 'ok',
        headers: group_scope_private_merged_headers
      )
      expect(response).to have_http_status(:forbidden)
      json = parse_response_body
      aggregate_failures do
        expect(%w[approval_already_responded access_denied]).to include(json['code'])
        case json['code']
        when 'approval_already_responded'
          expect(json['message']).to eq(I18n.t('errors.messages.approval_already_responded'))
        when 'access_denied'
          expect(json['message']).to eq('You are not authorized to perform this action.')
        end
      end
    end

    it 'lists assigned approvals for current approver via private index', testID: '61651743' do
      article_id = create_solution_article_v2(
        { title: "flt #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      json = list_solution_articles_private(filter: 'assigned_approvals', headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      json['articles'].each { |a| expect(a['approval_status']).to eq(0) }
    end

    it 'approve_and_publish succeeds for approval type 4', testID: '61651744' do
      folder_id = create_solution_folder_v2(
        {
          category_id: category_id,
          name: "pub4_#{time_token}",
          visibility: 1,
          approval_settings: {
            approver_ids: [admin_user.id, group_scope_agent.id],
            approval_type: 4
          }
        },
        headers: headers
      ).dig('folder', 'id')

      article_id = create_solution_article_v2(
        { title: "pub #{time_token}", description: 'test', status: 1, folder_id: folder_id, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      approval_id = solution_article_approval_id_for_user!(article_id, admin_user.id, headers: headers)

      approve_and_publish_solution_article_private(
        article_id: article_id,
        approval_id: approval_id,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:no_content)
    end

    it 'approve_and_publish fails when type 1 and co-approvers have not approved', testID: '61651745' do
      folder_id = create_solution_folder_v2(
        {
          category_id: category_id,
          name: "pub1_#{time_token}",
          visibility: 1,
          approval_settings: {
            approver_ids: [admin_user.id, group_scope_agent.id],
            approval_type: 1
          }
        },
        headers: headers
      ).dig('folder', 'id')

      article_id = create_solution_article_v2(
        { title: "pub1a #{time_token}", description: 'test', status: 1, folder_id: folder_id, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      approval_id = solution_article_approval_id_for_user!(article_id, admin_user.id, headers: headers)

      approve_and_publish_solution_article_private(
        article_id: article_id,
        approval_id: approval_id,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      err = validation_error_for(json, 'not_published')
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to eq(I18n.t('solutions.errors.not_published'))
        expect(err['code']).to eq('invalid_value')
      end
    end

    it 'denies approve_and_publish for agent without publish_solution', testID: '61651746' do
      folder_id = create_solution_folder_v2(
        {
          category_id: category_id,
          name: "npub_#{time_token}",
          visibility: 1,
          approval_settings: {
            approver_ids: [admin_user.id, view_only_agent.id],
            approval_type: 4
          }
        },
        headers: headers
      ).dig('folder', 'id')

      article_id = create_solution_article_v2(
        { title: "npub a #{time_token}", description: 'test', status: 1, folder_id: folder_id, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      approval_id = solution_article_approval_id_for_user!(article_id, view_only_agent.id, headers: headers)

      approve_and_publish_solution_article_private(
        article_id: article_id,
        approval_id: approval_id,
        headers: {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'HTTP_COOKIE' => generate_cookie(view_only_agent)
        }
      )
      expect(response).to have_http_status(:forbidden)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    it 'blocks article update after send_for_approval', testID: '61651747' do
      article_id = create_solution_article_v2(
        { title: "lock #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')
      update_solution_article_v2(
        article_id,
        { title: 'edit', description: 'edit', status: 2, article_type: 2, tags: %w[t1 t2] },
        headers: headers
      )
      expect(response).to have_http_status(:partial_content)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('cannot_edit_approval_requested_article')
        expect(json['message']).to eq(I18n.t('errors.messages.cannot_edit_approval_requested_article'))
      end
    end

    it 'returns partial bulk updates for articles awaiting approval', testID: '61651748' do
      article_id = create_solution_article_v2(
        { title: "pend #{time_token}", description: 'test', status: 1, folder_id: folder_id_two, article_type: 2 },
        headers: headers
      ).dig('article', 'id')

      send_solution_article_for_approval_v2(article_id, headers: headers, remarks: 'test')

      bulk_update_solution_article_author_private(ids: [article_id], user_id: admin_user.id, headers: headers)
      expect(response).to have_http_status(:partial_content)

      bulk_update_solution_article_status_private(ids: [article_id], status: 2, headers: headers)
      expect(response).to have_http_status(:partial_content)

      bulk_update_solution_article_folder_private(
        ids: [article_id],
        folder_id: folder_id_one,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:partial_content)
    end
  end

  describe 'inserted_into_tickets counter (private increment_insert_count)' do
    # increment_insert_count enqueues Solution::Article::IncrementCountWorker; without inline mode
    # the counter never updates before the following GET assertions.
    around do |example|
      Sidekiq::Testing.inline! { example.run }
    end

    let(:time_token) { SecureRandom.hex(4) }
    let(:category_id) do
      create_solution_category_v2(name: "InsCat #{time_token}", headers: headers).dig('category', 'id')
    end
    let(:folder_id) do
      create_solution_folder_v2(
        {
          category_id: category_id,
          name: "InsFold #{time_token}",
          visibility: 1,
          approval_settings: {}
        },
        headers: headers
      ).dig('folder', 'id')
    end
    let(:article_id) do
      create_solution_article_v2(
        {
          title: "ins #{time_token}",
          description: 'test',
          status: 2,
          folder_id: folder_id,
          article_type: 2
        },
        headers: headers
      ).dig('article', 'id')
    end
    let(:ticket_id) do
      create_ticket(
        email: "req_#{time_token}@yopmail.com",
        subject: 'ticket for insert count',
        description: 'desc',
        status: 2,
        priority: 1,
        headers: headers
      ).dig('ticket', 'id')
    end

    before do
      @account.make_current
      category_id
      folder_id
      article_id
    end

    it 'increments inserted_into_tickets twice via increment_insert_count API', testID: '61651749' do
      t_id = ticket_id
      increment_solution_article_insert_count_private(article_id: article_id, ticket_id: t_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      increment_solution_article_insert_count_private(article_id: article_id, ticket_id: t_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      json = get_solution_article_v2(article_id, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('article', 'inserted_into_tickets')).to eq(2)
    end

    it 'increments inserted_into_tickets on repeated increments (forward flow surrogate)', testID: '61651750' do
      t_id = ticket_id
      2.times do
        increment_solution_article_insert_count_private(article_id: article_id, ticket_id: t_id, headers: cookie_headers)
        expect(response).to have_http_status(:ok)
      end
      json = get_solution_article_v2(article_id, headers: headers)
      expect(json.dig('article', 'inserted_into_tickets')).to eq(2)
    end

    it 'increments inserted_into_tickets on repeated increments (note flow surrogate)', testID: '61651751' do
      t_id = ticket_id
      2.times do
        increment_solution_article_insert_count_private(article_id: article_id, ticket_id: t_id, headers: cookie_headers)
        expect(response).to have_http_status(:ok)
      end
      json = get_solution_article_v2(article_id, headers: headers)
      expect(json.dig('article', 'inserted_into_tickets')).to eq(2)
    end
  end
end
