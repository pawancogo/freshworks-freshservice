# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments

require_relative '../../spec_helper'
require_relative '../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

RSpec.describe AttachmentsController, type: :controller, v2_controller: true do
  include JsonPattern
  include AttachmentHelper
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Ticket::ArchivalHelper
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include PCRNoteTestHelper
  include Itil::ApiPlanningFieldsHelper
  include NoteHelper
  include GroupHelper
  include GroupsTestHelper
  include Catalog::ApiItemsTestHelper

  setup :activate_authlogic

  include SolutionsHelper
  include WorkspaceHelper
  before { setup }
  it 'create' do
    post :create, params: dummy_attachment_params
    assert_response(200)
  end
  it 'should not create an attachment size greater than 35MB' do
    allow_any_instance_of(Helpdesk::Attachment).to receive(:content_file_size).and_return(50.megabyte)
    params = { attachment: fixture_file_upload('image33kb.jpg', 'image/jpg')}
    allow(Rails.logger).to receive(:info).and_call_original
    expect(Rails.logger).to receive(:info).with(/Attaching file size of over 35 MB for account/).and_call_original
    post(:create, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'create with user' do
    allow(User).to(receive(:current).and_return(@agent))
    post :create, params: dummy_attachment_params
    assert_response(200)
  end
  it 'create invalid' do
    begin
      whitelist_attachment_extension(['.txt'])
      allow_any_instance_of(Helpdesk::Attachment).to(receive(:save).and_return(false))
      post(:create, construct_params({}))
      assert_response(500)
    ensure
      clear_whitelist_attachment_extension
    end
  end
  it 'paperclip no handler' do
    post(:create, construct_params(content: Faker::Lorem.characters(number: 10)))
    assert_response(422)
  end
  it 'destroy' do
    post :create, params: dummy_attachment_params
    response_data = parse_response(response.body).symbolize_keys!
    delete(:destroy, construct_params(id: response_data[:id].to_i))
    assert_response(204)
  end
  it 'destroy shared attachments' do
    begin
      stub_private_api
      create_shared_attachment
      allow(@controller).to receive(:attachment_params).and_return({})
      put(:update, params: request_params.merge!(id: @attachment.id, shared_attachable_id: @test_note.id))
      assert_response(204)
    ensure
      stub_public_api
    end
  end
  it 'destroy shared attachments with invalid attachment' do
    begin
      stub_private_api
      create_shared_attachment
      allow(@controller).to receive(:attachment_params).and_return({})
      put(:update, params: request_params.merge!(id: @attachment.id, shared_attachable_id: (@test_note.id + 10)))
      assert_response(404)
    ensure
      stub_public_api
    end
  end
  it 'destroy shared attachments with invalid' do
    allow_any_instance_of(Helpdesk::Attachment).to(receive(:destroy).and_return(false))
    create_shared_attachment
    allow(@controller).to receive(:attachment_params).and_return({})
    put(:update, params: request_params.merge!(id: @attachment.id, shared_attachable_id: @test_note.id))
    assert_response(500)

  end

  context '# with no access to attachment' do
    before(:each) do
      @problem_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
      @problem = create_problem(workspace_id: @problem_ws.display_id)
      @file = fixture_file_upload('/attachment.txt', 'text/plain')
      @new_it_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
      role = Role.find_by(name: 'IT Agent')
      @new_user = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role.id, workspace_id: @new_it_ws.display_id }]}).user
      @new_user.workspace_privileges.find_or_create_by({ user_id: @new_user.id, workspace_id: @new_it_ws.display_id })
    end

    after(:each) do
      @account.reload
      login_admin
      User.first.make_current
    end

    it 'should not destroy note attachment' do
      problm_note = create_problem_note(user_id: @agent.id, problem_id: @problem.id)
      problm_note.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problm_note.save
      login_as(@new_user)
      allow(controller).to receive(:process_denied) do
        controller.redirect_to(Helpdesk::ACCESS_DENIED_ROUTE)
      end
      delete(:destroy, params: construct_params(id: problm_note.attachments.first.id )[:params])
      expect(problm_note.reload.attachments.first).not_to be nil
    end

    it 'should not destroy Problem Cause attachment' do
      problem_cause = @problem.build_problem_cause(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_cause.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_cause.save
      login_as(@new_user)
      allow(controller).to receive(:process_denied) do
        controller.redirect_to(Helpdesk::ACCESS_DENIED_ROUTE)
      end
      delete(:destroy, params: construct_params(id: problem_cause.attachments.first.id )[:params])
      expect(problem_cause.reload.attachments.first).not_to be nil
    end

    it 'should not destroy Problem Imapct attachment' do
      problem_impact = @problem.build_problem_impact(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_impact.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_impact.save
      login_as(@new_user)
      allow(controller).to receive(:process_denied) do
        controller.redirect_to(Helpdesk::ACCESS_DENIED_ROUTE)
      end
      delete(:destroy, params: construct_params(id: problem_impact.attachments.first.id )[:params])
      expect(problem_impact.reload.attachments.first).not_to be nil
    end

    it 'should not destroy Problem Symptom attachment' do
      problem_symptom = @problem.build_problem_symptom(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_symptom.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_symptom.save
      login_as(@new_user)
      allow(controller).to receive(:process_denied) do
        controller.redirect_to(Helpdesk::ACCESS_DENIED_ROUTE)
      end
      delete(:destroy, params: construct_params(id: problem_symptom.attachments.first.id )[:params])
      expect(problem_symptom.reload.attachments.first).not_to be nil
    end
  end

  context '# with proper access to attachment' do
    before(:each) do
      @problem = create_problem(workspace_id: Workspace.primary_workspace.id)
      @file = fixture_file_upload('/attachment.txt', 'text/plain')
      role = Role.find_by(name: 'IT Agent')
      @new_user = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role.id, workspace_id: Workspace.primary_workspace_display_id }]}).user
      @new_user.workspace_privileges.find_or_create_by({ user_id: @new_user.id, workspace_id: Workspace.primary_workspace.display_id })
    end

    after(:each) do
      @account.reload
      login_admin
      User.first.make_current
    end

    it 'destroy note attachment should be successful' do
      problm_note = create_problem_note(user_id: @agent.id, problem_id: @problem.id)
      problm_note.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problm_note.save
      login_as(@new_user)
      delete(:destroy, params: construct_params(id: problm_note.attachments.first.id )[:params])
      expect(problm_note.reload.attachments.first).to be nil
    end

    it 'destroy Problem Cause attachment should be successful' do
      problem_cause = @problem.build_problem_cause(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_cause.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_cause.save
      login_as(@new_user)
      delete(:destroy, params: construct_params(id: problem_cause.attachments.first.id )[:params])
      expect(problem_cause.reload.attachments.first).to be nil
    end

    it 'destroy Problem Imapct attachment should be successful' do
      problem_impact = @problem.build_problem_impact(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_impact.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_impact.save
      login_as(@new_user)
      delete(:destroy, params: construct_params(id: problem_impact.attachments.first.id )[:params])
      expect(problem_impact.reload.attachments.first).to be nil
    end

    it 'destroy Problem Symptom attachment should be successful' do
      problem_symptom = @problem.build_problem_symptom(description_html: Faker::Lorem.paragraph, user_id: @problem.requester_id)
      problem_symptom.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_symptom.save
      login_as(@new_user)
      delete(:destroy, params: construct_params(id: problem_symptom.attachments.first.id )[:params])
      expect(problem_symptom.reload.attachments.first).to be nil
    end
  end

  it 'create attachment content with invalid extension' do
    begin
      whitelist_attachment_extension(['.pdf'])
      params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt',
                 content_file_size: 4194, content_content_type: 'text/plain' }
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
      errors = JSON.parse(response.body)['errors'].first
      expect('Invalid attachment extension').to(eq(errors['message']))
    ensure
      clear_whitelist_attachment_extension
    end
  end
  it 'create attachment content with valid extension' do
    begin
      whitelist_attachment_extension(['.txt'])
      params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt',
                 content_file_size: 4194, content_content_type: 'text/plain' }
      post(:create, params: construct_params(params)[:params])
      assert_response(200)
    ensure
      clear_whitelist_attachment_extension
    end
  end
  it 'create attachment with invalid extension' do
    begin
      whitelist_attachment_extension(['.txt'])
      params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments',
                 content_file_size: 4194, content_content_type: 'text/plain' }
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
      errors = JSON.parse(response.body)['errors'].first
      expect('Invalid attachment extension').to(eq(errors['message']))
    ensure
      clear_whitelist_attachment_extension
    end
  end
  it 'create attachment with empty extension' do
    begin
      whitelist_attachment_extension(['.txt'])
      allow(Account).to receive(:current).and_return(Account.current)
      allow(Account.current).to receive(:allow_empty_extension?).and_return(true)
      params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments',
                 content_file_size: 4194, content_content_type: 'text/plain' }
      post(:create, params: construct_params(params)[:params])
      assert_response(200)
    ensure
      clear_whitelist_attachment_extension
    end
  end
  context 'callback order' do
    it 'executes verify_authenticity_token after set_current_account' do
      callbacks = described_class._process_action_callbacks
                                .select { |callback| callback.kind == :before }
                                .map(&:filter)
      set_current_account_index = callbacks.index(:set_current_account)
      verify_authenticity_token_index = callbacks.index(:verify_authenticity_token)
      expect(set_current_account_index).to be < verify_authenticity_token_index
    end
  end

  context 'when user with out publish solution privilege tries deletion of attachment' do
    it 'returns access denied error' do
      workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active]})
      category = create_category(workspace_id: workspace.display_id)
      folder = create_folder(category_id: category.id, is_default: true, workspace_id: workspace.display_id)
      article = create_article(folder_id: folder.id, workspace_id: workspace.display_id)
      attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                             description: Faker::Name.first_name,
                                             account_id: article.account_id)
      attachment.save
      allow_any_instance_of(User).to receive(:privilege?).with(:publish_solution, any_args).and_return(false)
      allow(@controller).to receive(:flash).and_return({ notice: nil })
      delete :destroy, params: { id: attachment.id }
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  context 'when user with publish solution privilege tries deletion of attachment' do
    it 'should delete the attachment' do
      workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active]})
      category = create_category(workspace_id: workspace.display_id)
      folder = create_folder(category_id: category.id, is_default: true, workspace_id: workspace.display_id)
      article = create_article(folder_id: folder.id, workspace_id: workspace.display_id)
      attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                             description: Faker::Name.first_name,
                                             account_id: article.account_id)
      attachment.save
      allow_any_instance_of(User).to receive(:privilege?).with(:publish_solution, any_args).and_return(true)
      delete :destroy, params: { id: attachment.id }
      expect(response.status).to eq(204)
    end
  end

  context 'nonlogin attachment updation case' do
    it 'should not update attachment in nonlogin' do
      new_user = add_new_user(Account.current)
      login_as(new_user)
      new_user.destroy
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      ticket = create_ticket({ status: 2, attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      allow_any_instance_of(AttachmentsController).to receive(:action).and_return(:update)
      delete :destroy, params: { id: ticket.attachments.first.id }
      assert_response(401)
    end

    it 'should allow to destroy user draft attachment in nonlogin' do
      new_user = add_new_user(Account.current)
      login_as(new_user)
      new_user.destroy
      attachment = create_user_draft_attachment
      allow_any_instance_of(AttachmentsController).to receive(:action).and_return(:update)
      delete :destroy, params: { id: attachment.id }
      assert_response(204)
    end

    it 'allows attachment creation in nonlogin' do
      new_user = add_new_user(Account.current)
      login_as(new_user)
      new_user.destroy
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      ticket = create_ticket({ status: 2, attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      assert_response(200)
      expect(ticket.attachments.first.content_file_name).to eq(file.original_filename)
    end
  end

  context 'when used is not logged in' do
    context 'when anonymous tickets is enabled' do
      it 'allows attachment creation' do
        params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain' }
        @request.env['CONTENT_TYPE'] = 'application/json'
        @account.features.anonymous_tickets.destroy
        allow_any_instance_of(AttachmentsController).to receive(:logged_in?).and_return(true)
        allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(false)
        post :create, params: construct_params(params)[:params]
        assert_response(200)
      ensure
        @account.features.anonymous_tickets.create
      end
    end

    context 'when feedback widget is enabled' do
      it 'allows attachment creation' do
        params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain' }
        @request.env['CONTENT_TYPE'] = 'application/json'
        @account.features.anonymous_tickets.destroy
        allow_any_instance_of(AttachmentsController).to receive(:logged_in?).and_return(nil)
        allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(true)
        post :create, params: construct_params(params)[:params]
        assert_response(200)
      ensure
        @account.features.anonymous_tickets.create
      end
    end

    context 'when anonymous ticket and feedback widget creation is disabled' do
      it 'sends access denided' do
        params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain' }
        @request.env['CONTENT_TYPE'] = 'application/json'
        @account.features.anonymous_tickets.destroy
        allow_any_instance_of(AttachmentsController).to receive(:logged_in?).and_return(nil)
        allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(false)
        post :create, params: construct_params(params)[:params]
        assert_response(403)
      ensure
        @account.features.anonymous_tickets.create
      end
    end
  end

  it 'when anonymous tickets are enabled' do
    params = { content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000', content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain' }
    @request.env['CONTENT_TYPE'] = 'application/json'
    @account.features.anonymous_tickets.create
    post :create, params: construct_params(params)[:params]
    assert_response(200)
  end

  context 'ESM Attachment preview' do
    it 'should return attachment without previous attachment_id' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      get :preview_attachment, format: 'json', params: controller_params({ ticket_id: test_ticket.id, id: helpdesk_attachment.id, attachable_type: helpdesk_attachment.attachable_type, include: 'adjacent_attachments' })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['meta']['previous_attachment_id'].present?).to be_eql(false)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
    end

    it 'should return uploaded_by as system user in attachment' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      allow(User).to receive(:current).and_return(nil)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      allow(User).to receive(:current).and_return(@agent)
      get :preview_attachment, format: 'json', params: controller_params({ ticket_id: test_ticket.id, id: helpdesk_attachment.id, attachable_type: helpdesk_attachment.attachable_type, include: 'adjacent_attachments' })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
      expect(preview_attachment['attachment']['uploaded_by']).to be_eql(Account.current.system_user_from_cache.name)
    end

    it 'should return attachment without meta' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      get :preview_attachment, format: 'json', params: controller_params({ ticket_id: test_ticket.id, id: helpdesk_attachment.id, attachable_type: helpdesk_attachment.attachable_type })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['meta'].present?).to be_eql(false)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
    end

    it 'should return attachment with previous attachment_id' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      6.times do
        build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      end
      get :preview_attachment, format: 'json', params: controller_params({ ticket_id: test_ticket.id, id: test_ticket.linked_attachments.first.id, attachable_type: 'Helpdesk::Ticket', include: 'adjacent_attachments' })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['meta']['previous_attachment_id'].present?).to be_eql(true)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
    end

    it 'should return attachment without ticket' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @account.id, attachable_type: 'Account' })
      get :preview_attachment, format: 'json', params: controller_params({ id: helpdesk_attachment.id, attachable_type: helpdesk_attachment.attachable_type, include: 'adjacent_attachments' })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
    end

    it 'should return attachment with next attachment_id' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      6.times do
        build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      end
      get :preview_attachment, format: 'json', params: controller_params({ ticket_id: test_ticket.id, id: test_ticket.linked_attachments.last.id, attachable_type: 'Helpdesk::Ticket', include: 'adjacent_attachments' })[:params]
      preview_attachment = JSON.parse(response.body)
      expect(preview_attachment['meta']['next_attachment_id'].present?).to be_eql(true)
      expect(preview_attachment['attachment'].present?).to be_eql(true)
    end

    it 'should create attachment mapping with attachable_type note' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      note = create_note({ source: 5, ticket_id: test_ticket.id, user_id: @agent.id })
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      expect(attachment.attachment_mapping.present?).to be_eql(true)
    end

    it 'should create attachment mapping with attachable_type ticket' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      expect(attachment.attachment_mapping.present?).to be_eql(true)
    end

    it 'should create attachment mapping with attachable_type requested_item' do
      test_ticket = create_service_request
      requested_item = test_ticket.requested_catalog_items.first
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: requested_item.id, attachable_type: 'Catalog::RequestedItem' })
      expect(attachment.attachment_mapping.present?).to be_eql(true)
    end

    it 'should delete attachment mapping with attachable_type note' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      note = create_note({ source: 5, ticket_id: test_ticket.id, user_id: @agent.id })
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      note.update(deleted: true)
      expect(attachment.reload.attachment_mapping.blank?).to be_eql(true)
    end

    it 'should delete attachment mapping with attachable_type requested_document' do
      test_ticket = create_service_request
      requested_item = test_ticket.requested_catalog_items.first
      document = create_doc_template(Workspace.primary_workspace, @attachment)
      note = create_note({ source: 5, ticket_id: test_ticket.id, user_id: @agent.id })
      req_doc = Catalog::RequestedDocument.create!(template_id: document.id, user_id: @agent.id, note_id: note.id, active: true, requested_item_id: requested_item.id)
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      req_doc.reload
      req_doc.active = false
      req_doc.save
      expect(attachment.reload.attachment_mapping.blank?).to be_eql(true)
    end

    it 'should not delete attachment mapping line coverage' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      note = create_note({ source: 5, ticket_id: test_ticket.id, user_id: @agent.id })
      attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      attachment.attachment_mapping.destroy
      note.update(deleted: true)
      expect(attachment.reload.attachment_mapping.blank?).to be_eql(true)
    end
  end

  context 'Download Attachment Public API' do

    before(:each) do
      stub_public_api
    end

    before_all do
      @file = fixture_file_upload('/attachment.txt', 'text/plain')
      @test_ticket = create_ticket({ status: 2, attachments: {resource: @file , description: Faker::Lorem.characters(number: 10)}, requester_id: @agent.id })
      @test_prblm = create_problem
      @test_release = create_release
      @test_change = create_change({ requester_id: @agent.id })
    end

    it 'should download an ticket attachment' do
      get :show, params: {id: @test_ticket.attachments.first.id}
      response.should be_redirect
    end

    it 'should download attachment of archived ticket' do
      test_tkt = create_ticket({ status: 5, attachments: {resource: @file , description: Faker::Lorem.characters(number: 10)}, requester_id: @agent.id })
      tkt_id = test_tkt.id
      stub_archived_lego_record(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      allow(@controller).to receive(:can_download?).and_return(true)
      get :show, params: { id: test_tkt.attachments.first.id }
      response.should be_redirect
    end

    it 'should throw access denied for customer' do
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      get :show, params: {id: @test_ticket.attachments.first.id}
      expect(response.status).to eq(403)
    end

    it "should download problem cause's attachment" do
      problem_cause = @test_prblm.build_problem_cause(description_html: Faker::Lorem.paragraph, user_id: @test_prblm.requester_id)
      problem_cause.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_cause.save
      get :show, params: {id: problem_cause.attachments.first.id}
      response.should be_redirect
    end

    it 'should download document template attachment' do
      document_template = create_doc_template(Workspace.primary_workspace)
      attachment = build_fixture_attachment(
        'spec/fixtures/files/tables.docx',
        :attachments,
        { attachable_id: document_template.id, attachable_type: 'DocumentTemplate' }
      )
      get :show, params: { id: attachment.id }
      expect(response).to be_redirect
    end

    it "should download problem symptom's attachment" do
      problem_symptom = @test_prblm.build_problem_symptom(description_html: Faker::Lorem.paragraph, user_id: @test_prblm.requester_id)
      problem_symptom.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_symptom.save
      get :show, params: {id: problem_symptom.attachments.first.id}
      response.should be_redirect
    end

    it "should download problem impacts's attachment" do
      problem_impact = @test_prblm.build_problem_impact(description_html: Faker::Lorem.paragraph, user_id: @test_prblm.requester_id)
      problem_impact.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      problem_impact.save
      get :show, params: {id: problem_impact.attachments.first.id}
      response.should be_redirect
    end

    it "should download release build plan's attachment" do
      build_plan = @test_release.build_build_plan(description_html: Faker::Lorem.paragraph, user_id: @test_release.requester_id)
      build_plan.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      build_plan.save
      get :show, params: {id: build_plan.attachments.first.id}
      response.should be_redirect
    end

    it "should download release test plan's attachment" do
      test_plan = @test_release.build_test_plan(description_html: Faker::Lorem.paragraph, user_id: @test_release.requester_id)
      test_plan.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      test_plan.save
      get :show, params: {id: test_plan.attachments.first.id}
      response.should be_redirect
    end

    it 'should download assets attachment' do
      asset = create_config_item
      attachment = asset.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
      attachment.save
      get :show, params: {id: asset.attachments.first.id }
      response.should be_redirect
    end

    it "should not download a change's attachment when agent(requester) have assigned item scope" do
      @test_change.attachments.build(content: @file,
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
      @test_change.save
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      get :show, params: { id: @test_change.attachments.first.id }
      expect(response.status).to eq(403)
    end

    it 'should not download attachment of unaccessible ticket' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:secret_groups).and_return(true)
      agent = add_test_agent(@account)
      user = add_new_user(@account)
      user.make_current
      restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [agent.id], leader_list: [agent.id]})
      test_ticket = create_ticket({ status: 2, attachments: {resource: @file , description: Faker::Lorem.characters(number: 10)}, requester_id: user.id} , restricted_group)
      get :show, params: {id: test_ticket.attachments.first.id}
      expect(response.status).to eq(403)
    ensure
      test_ticket&.destroy
      agent&.destroy
      user&.destroy
      restricted_group&.destroy
    end

    describe 'communication model attachemnt' do
      let(:communication) do
        commnctn = FactoryBot.create(:communication, account: @account, object_id: @account.tickets.first.display_id)
        commnctn.attachments.build(content: @file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        commnctn.save
        return commnctn
      end

      context 'with proper privileges' do
        it 'should download communication attachments' do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, any_args).and_return(true)
          get :show, params: { id: communication.attachments.first.id }
          response.should be_redirect
        end
      end

      context 'without proper privileges' do
        it 'should not download communication attachments' do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, any_args).and_return(false)
          get :show, params: { id: communication.attachments.first.id }
          expect(response.status).to eq(403)
        end
      end
    end

    describe 'requesters with view_department_changes_in_portal' do
      before(:each) do
        department = @account.departments.create(name: Faker::Name.name, description: Faker::Lorem.characters(number: 50))
        @user = add_new_user(@account)
        user2 = add_new_user(@account)
        user2.departments =  [department]
        @user.departments =  [department]
        @user.save
        @user.make_current
        @change = create_change({requester_id: user2.id})
        @change.department = department
        @change.attachments.build(content: @file,
                               description: Faker::Lorem.characters(number: 10),
                               account_id: @account.id)
        @change.save
      end
      it "should download a change's attachment when requester have view_department_changes_in_portal access and change belongs to coresponding department" do
        allow_any_instance_of(described_class).to receive(:privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:current_user).and_return(@user)
        allow_any_instance_of(User).to receive(:view_department_changes_in_portal?).and_return(true)
        allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
        get :show, params: { id: @change.attachments.first.id }
        expect(response.status).to eq(302)
      end

      it 'should download a planning fields attachment when requester have view_department_changes_in_portal access and change belongs to coresponding department' do
        build_planning_field(@change, 'change_reason')
        @change.change_reason.attachments.create(
                               content: @file,
                               description: Faker::Lorem.characters(number: 10),
                               account_id: @account.id)
        allow_any_instance_of(described_class).to receive(:privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:current_user).and_return(@user)
        allow_any_instance_of(User).to receive(:view_department_changes_in_portal?).and_return(true)
        allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
        get :show, params: { id: @change.change_reason.attachments.first.id }
        expect(response.status).to eq(302)
      end

      it "should not download a change's attachment when requester have view_department_changes_in_portal access and change does not belongs to coresponding department" do
        department = @account.departments.create(name: Faker::Name.name, description: Faker::Lorem.characters(number: 50))
        @change.department = department
        @change.save
        allow_any_instance_of(described_class).to receive(:privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:current_user).and_return(@user)
        allow_any_instance_of(User).to receive(:view_department_changes_in_portal?).and_return(true)
        allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
        get :show, params: { id: @change.attachments.first.id }
        expect(response.status).to eq(403)
      end

      it "should not check view_department_changes_in_portal for downloading a change's attachment when requester is agent" do
        user = create_agent_object(@account)
        change = create_change({requester_id: user.id})
        change.attachments.build(content: @file,
                               description: Faker::Lorem.characters(number: 10),
                               account_id: @account.id)
        change.save
        allow_any_instance_of(described_class).to receive(:privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:current_user).and_return(user)
        allow_any_instance_of(User).to receive(:view_department_changes_in_portal?).and_return(true)
        allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
        get :show, params: { id: change.attachments.first.id }
        expect(response.status).to eq(403)
      end
    end
  end

  context 'requested item attachment cases' do

    before_all do
      @ticket = create_service_request
      requested_item = @ticket.requested_catalog_items.first
      requested_item.attachments << build_attachment
      requested_item.save!
      @attachment_id = requested_item.default_attachments.first.id
    end

    before(:each) do
      login_admin
    end

    it 'access requested item attachments - parent ticket' do
      get :show, params: { id: @attachment_id }
      response.should be_redirect
    end

    it 'access requested item attachments - child ticket' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:minor_ticket?).and_return(true)
      get :show, params: { id: @attachment_id }
      response.should be_redirect
    end

    it 'access requested item attachments - no child ticket parent ticket' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:minor_ticket?).and_return(true)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow(controller).to receive(:check_privilege).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket).and_return(@ticket)
      get :show, params: { id: @attachment_id }
      response.should be_redirect
    end

    it 'access requested item attachments - public approvals page' do
      parameters = { approvable_id: @ticket.id, member_id: User.first.id, delegatee_id: User.first.id, token: Faker::Lorem.sentence, deleted: false, remark: Faker::Lorem.paragraph, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket' }
      approval = FactoryBot.create(:itil_approvals, parameters)
      token = JWT.encode([approval.id], Helpdesk::SECRET_2)
      allow(controller).to receive(:ticket_accesss_through_req_or_cc?).and_return(false)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      get :show, params: { id: @attachment_id, approval_token: token }
      response.should be_redirect
    end

    it 'access ticket attachments - public approvals page' do
      @ticket.attachments << build_attachment
      @ticket.save!
      parameters = { approvable_id: @ticket.id, member_id: User.first.id, delegatee_id: User.first.id, token: Faker::Lorem.sentence, deleted: false, remark: Faker::Lorem.paragraph, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket' }
      approval = FactoryBot.create(:itil_approvals, parameters)
      token = JWT.encode([approval.id], Helpdesk::SECRET_2)
      allow(controller).to receive(:ticket_accesss_through_req_or_cc?).and_return(false)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      get :show, params: { id: @ticket.attachments.first.id, approval_token: token }
      response.should be_redirect
    end

    it 'destroy attachment - child ticket' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:minor_ticket?).and_return(true)
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket).and_return(@ticket)
      delete(:destroy, construct_params(id: @attachment_id))
      assert_response(204)
    end

    it 'destroy attachment - parent ticket' do
      requested_item = @ticket.requested_catalog_items.first
      requested_item.attachments << build_attachment
      requested_item.save!
      attachment_id = requested_item.default_attachments.first.id
      delete(:destroy, construct_params(id: attachment_id))
      assert_response(204)
    end
  end

  it 'create attachment using multipart upload' do
    expect { post :create, params: { attachment: fixture_file_upload('image33kb.jpg', 'image/jpg'), version: 'v2', format: :json}, headers: { 'Content-Type' => 'multipart/form-data' } }.to change(Helpdesk::Attachment, :count).by(1)
    expect(response).to have_http_status(:success)
  end

  context 'content_file_size limit validation' do

    it 'should not be less than 0' do
      params = dummy_attachment_params
      params[:content_file_size] = -1
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
    end

    it 'should not be greater than max int' do
      params = dummy_attachment_params
      params[:content_file_size] = 9223372036854775808
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
    end
  end

  context 'content_updated_at limit validation' do

    it 'should not be less than 0' do
      params = dummy_attachment_params
      params[:content_updated_at] = -1
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
    end

    it 'should not be greater than max int' do
      params = dummy_attachment_params
      params[:content_updated_at] = 2147483648
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
    end
  end

  def create_doc_template(workspace, attachment = nil)
    allow_any_instance_of(DocumentTemplate).to receive(:collect_model_changes).and_return(true)
    doc_template = workspace.document_templates.create!(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
    doc_template.update_columns(attachment_id: attachment.id) if attachment.present?
    doc_template
  end

  def create_shared_attachment
    test_ticket = create_ticket
    @test_note = create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2)
    @attachment = @account.attachments.build(content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Account', attachable_id: 1)
    @attachment.save!
    @test_note.shared_attachments.build(attachment_id: @attachment.id)
    @test_note.save!
  end

  def dummy_attachment_params
    params = {
      content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000',
      content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain'
    }
    construct_params(params)[:params]
  end
end
