# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper'
require_relative '../../../../document_generator/spec/document_generator_helper.rb'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ConversationsTestHelper
  include ControllerTestHelper
  include EmployeeOnboardingHelper
  include OffboardingHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include ClientHelper
  include UsersHelper
  include RolesHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::ProductHelper
  include SurveysHelper
  include WorkspacesHelper
  include AutomationsHelper
  include WorkloadHelper
  include AccountHelper
  # include Ticket::WorkspaceHelper
  include Ticket::ChangeAssociationHelper
  include Redis::RedisKeys
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include ConfigHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper
  include Catalog::ItemHelper
  include ::DepartmentsTestHelper
  include Itil::BoLegoHelper
  include DocumentGeneratorHelper

  before { setup }

  def timesheet_form_setup
    @account.time_sheet_form.destroy if @account.time_sheet_form
    time_sheet_form = @account.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
    time_sheet_form.save!
  end

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#update' do
    context 'private' do
      before_all do
        Workspace.primary_workspace.make_current
        # Setup date only field
        @date_only_field = create_custom_field('test_tkt_custom_dateonly_field', 'date', { date_only: true })
        @date_only_field.required_for_closure = true
        @date_only_field.save
        @account.tickets.reload.destroy_all
        @account.reload
      end

      before(:each) do
        stub_private_api
      end

      context 'date only field filled' do
        it 'update with source for unresolved ticket' do
          test_tkt = create_ticket({ status: 1, source: 2, custom_field: { @date_only_field.name => Time.zone.now.strftime('%Y-%m-%d')} })
          test_tkt.reload
          put :update, construct_params({ id: test_tkt.display_id }, { source: 3 } )
          assert_response 200
        ensure
          test_tkt&.destroy
        end

        it 'update with source for unresolved ticket with valid_after_ui_br_exclusion as false' do
          test_tkt = create_ticket({ status: 1, source: 2, custom_field: { @date_only_field.name => Time.zone.now.strftime('%Y-%m-%d')} })
          test_tkt.reload
          error_msg = "{\"message\":\"We're sorry, but something went wrong.\"}"
          allow(controller).to receive(:valid_after_ui_br_exclusion?).and_return(false)
          allow(controller).to receive(:render_base_error).and_return(error_msg)
          put :update, construct_params({ id: test_tkt.display_id }, { source: 3 } )
          expect(response).to have_http_status(204)
        ensure
          test_tkt&.destroy
        end

        it 'update with source for unresolved ticket with valid_after_ui_br_exclusion as true and trigger ml feedback worker' do
          @account.features.ml_tfs.create
          allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
          expect(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
          test_tkt = create_ticket({ status: 1, source: 2, custom_field: { @date_only_field.name => Time.zone.now.strftime('%Y-%m-%d')} })
          test_tkt.show_ml_tfs = true
          predicted_fields = {'group_id' => '2'}
          test_tkt.ml_tfs_attributes[:fields] = predicted_fields
          test_tkt.save
          test_tkt.reload
          params = {source: 3}
          allow(controller).to receive(:private_ember_update_api?).and_return(true)
          allow_any_instance_of(Ticket::TicketsController).to receive(:@ticket_delegator).and_return([])
          count = Ml::TicketFieldSuggester::Feedback.jobs.count
          put :update, construct_params({ id: test_tkt.display_id }, { source: 3 } )
          expect(Ml::TicketFieldSuggester::Feedback.jobs.count).to eq(count + 1)
          result = JSON.parse(response.body)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['ticket']['source']).to eq(params[:source])
        ensure
          test_tkt&.destroy
        end

        it 'updates the custom fields and trigger ml feedback worker' do
          @account.features.ml_tfs.create
          allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
          allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
          allow(Config).to receive(:ml_tfs_config).and_return({ fields: %w[test_custom_dropdown], threshold: 'high', enabled: true })
          field = create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], nil, primary_workspace.display_id)
          expect(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
          test_tkt = create_ticket({ status: 1, source: 2, custom_field: { @date_only_field.name => Time.zone.now.strftime('%Y-%m-%d')} })
          test_tkt.show_ml_tfs = true
          test_tkt.custom_field = {field.name => 'Get Smart'}
          predicted_fields = {'group_id' => '2', 'test_custom_dropdown' => 'Armaggedon'}
          test_tkt.ml_tfs_attributes[:fields] = predicted_fields
          test_tkt.save
          test_tkt.reload
          allow(controller).to receive(:private_ember_update_api?).and_return(true)
          allow_any_instance_of(Ticket::TicketsController).to receive(:@ticket_delegator).and_return([:source, :custom_field])
          count = Ml::TicketFieldSuggester::Feedback.jobs.count
          put :update, params: { version: 'v2', format: :json, id: test_tkt.display_id, source: 3, custom_fields: { 'test_custom_dropdown' => 'Pursuit of Happiness' } }
          expect(Ml::TicketFieldSuggester::Feedback.jobs.count).to eq(count + 1)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          test_tkt&.destroy
        end

        it 'update with closure status' do
          test_tkt = create_ticket({ status: 1, source: 2, custom_field: { @date_only_field.name => Time.zone.now.strftime('%Y-%m-%d')} })
          test_tkt.reload
          put :update, construct_params({ id: test_tkt.display_id }, { status: 3 } )
          assert_response 200
        ensure
          test_tkt&.destroy
        end

        it 'test tabs child_tickets' do
          stub_private_api
          test_tkt = create_ticket({status: 5})
          get :tabs, construct_params({id: test_tkt.display_id, version: 'private'})
          assert_response 200
        ensure
          stub_public_api
        end
      end
    end

    context 'v2 put tickets API' do
      it 'should not update if proper ticket type is not given for nonesm account' do
        sample_ticket = create_ticket(status: 2)
        put :update, construct_params({ id: sample_ticket.display_id }, { type: 'request' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(@response.body)['errors'][0]
        expect(errors['message']).to eql("It should be one of these values: '#{TicketConstants::INC_SR_MI_TYPES.join(',')}'")
      end

      it 'should update and override the cc_emails if valid array of emails is provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: %w[ram@freshservice.com diana@freshservice.com] }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to contain_exactly(params[:cc_emails][0], params[:cc_emails][1])
      end

      it 'should update the cc_emails to empty if empty array is provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: [] }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to be_empty
      end

      it 'should update the cc_emails to empty if null value is provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: nil }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to be_empty
      end

      it 'should update the cc_emails to empty if [null] value is provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: nil }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to be_empty
      end

      it 'should update the cc_emails if [null, rahul@freshservice.com, gaia@freshservice.com] value is provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[zeus@freshservice.com poseidon@freshservice.com] })
        params = { cc_emails: [nil, 'rahul@freshservice.com', 'gaia@freshservice.com'] }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to contain_exactly(params[:cc_emails][1], params[:cc_emails][2])
      end

      it 'should not update the cc_emails if cc_emails is not provided' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { subject: 'No cc_emails' }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['cc_emails']).to contain_exactly(sample_ticket.cc_emails[0], sample_ticket.cc_emails[1])
      end

      it 'should throw error if string is provided instead of array in cc_emails' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: 'String' }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]['field']).to eql('cc_emails')
        expect(result['errors'][0]['message']).to eql('The value provided is of type String.It should be of type Array')
      end

      it 'should throw error if invalid emails are provided in array of cc_emails' do
        sample_ticket = create_ticket({ status: 2, cc_emails: %w[rahul@freshservice.com gaia@freshservice.com] })
        params = { cc_emails: %w[rahulfreshservicecom gaia.freshservice.com] }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]['field']).to eql('cc_emails')
        expect(result['errors'][0]['message']).to eql("It should be in the 'valid email address' format")
      end

      it 'should set group_escalated of the ticket to false everytime we update group for that ticket' do
        test_ticket = fetch_ticket
        ticket_states = test_ticket.ticket_states
        ticket_states.group_escalated = true
        ticket_states.save(validate: false)
        test_ticket.reload
        group_id = create_group(@account).id
        params = { description: 'abc', group_id: group_id }
        put :update, construct_params({id: test_ticket.display_id }, params)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(test_ticket.reload.group_id).to eql(group_id)
        expect(ticket_states.reload.group_escalated).to be(false)
      ensure
        test_ticket&.destroy
      end

      it 'should update ticket with comma seperated tag values ' do
        sample_ticket = fetch_ticket
        tags = ["#{Faker::Name.name},#{Faker::Name.name}"]
        params_hash = update_ticket_params_hash.merge(tags: tags)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['tags']).to eql(tags)
      end

      it 'should update ticket with description value nil when it is not mandatory' do
        desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
        desc_field_entry.update(required: false)
        sample_ticket = fetch_ticket
        params_hash = update_ticket_params_hash.merge(description: nil)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        desc_field_entry.update(required: true)
      end

      it 'should update ticket with description value intent base cache should be clear' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        sample_ticket = fetch_ticket
        params_hash = update_ticket_params_hash.merge(description: 'testing value')
        user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id}
        key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id, user_id: @agent.id}
        response_text = 'This is a response from ChatGPT'
        BaseRedis.add_to_hash(key, 'en', response_text)
        BaseRedis.sadd(user_key, @agent.id)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = BaseRedis.get_full_hash(key)['en']
        expect(result).to be_eql(nil)
      end

      it 'should update ticket with description value and user cache not present base cache should not be clear' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        sample_ticket = fetch_ticket
        params_hash = update_ticket_params_hash.merge(description: 'testing value')
        key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id, user_id: @agent.id}
        response_text = 'This is a response from ChatGPT'
        BaseRedis.add_to_hash(key, 'en', response_text)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = BaseRedis.get_full_hash(key)['en']
        expect(result).not_to be_eql(nil)
      end

      it 'should update ticket with description value and two user cache present base cache should be clear' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        agent = add_test_agent
        sample_ticket = fetch_ticket
        params_hash = update_ticket_params_hash.merge(description: 'testing value')
        user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id}
        key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id, user_id: @agent.id}
        intent_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:confirm_resolution] % {account_id: Account.current.id, ticket_display_id: sample_ticket.display_id, user_id: agent.id}
        response_text = 'This is a response from ChatGPT'
        BaseRedis.add_to_hash(intent_key, 'en', response_text)
        BaseRedis.add_to_hash(key, 'en', response_text)
        BaseRedis.sadd(user_key, @agent.id)
        BaseRedis.sadd(user_key, agent.id)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = BaseRedis.get_full_hash(key)['en']
        result1 = BaseRedis.get_full_hash(intent_key)['en']
        expect(result).to be_nil
        expect(result1).to be_nil
      end

      it 'should update default ticket fields with bypass_mandatory fields check for admin user' do
        desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
        initial_val = desc_field_entry.required
        desc_field_entry.update(required: true)
        sample_ticket = fetch_ticket
        params_hash = ticket_params_hash.merge(description: nil)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true' }, params_hash.except(:tags))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        desc_field_entry.update(required: initial_val)
        sample_ticket&.destroy
      end

      it 'should not update default ticket fields with bypass_mandatory fields check for non admin user' do
        desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
        initial_val = desc_field_entry.required
        desc_field_entry.update(required: true)
        sample_ticket = fetch_ticket
        params_hash = ticket_params_hash.merge(description: nil)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true' }, params_hash.except(:tags))
        expect(response).to have_http_status(403)
      ensure
        desc_field_entry.update(required: initial_val)
        sample_ticket&.destroy
      end

      it 'should update default ticket fields without bypass_mandatory fields check' do
        desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
        initial_val = desc_field_entry.required
        desc_field_entry.update(required: true)
        sample_ticket = fetch_ticket
        params_hash = ticket_params_hash.merge(description: nil)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        desc_field_entry.update(required: initial_val)
        sample_ticket&.destroy
      end

      it 'should update custom ticket fields with bypass_mandatory fields check for admin user' do
        custom_text_field = create_custom_field(Faker::Lorem.word, 'text')
        custom_text_field.required = true
        custom_text_field.save
        sample_ticket = fetch_ticket
        params_hash = ticket_params_hash
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true'},  params_hash.except(:tags))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        sample_ticket&.destroy
        custom_text_field&.destroy
      end

      it 'should update ticket fields with bypassing mandatory fields check with business rules' do
        create_business_rule
        sample_ticket = create_ticket(ticket_params_hash)
        params_hash = ticket_params_hash.merge(group_id: nil)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        allow(controller).to receive(:valid_after_ui_br_exclusion?).and_return(true)
        allow(controller).to receive(:delegator_validation).and_return(true)
        expect(controller).not_to receive(:itil_ticket_changes)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true'},  params_hash.except(:tags))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        destroy_business_rule
        sample_ticket&.destroy
      end

      it 'should not update ticket fields without bypassing mandatory fields check with business rules' do
        create_business_rule
        sample_ticket = create_ticket(ticket_params_hash)
        params_hash = ticket_params_hash.merge(group_id: nil)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        result = result['errors'][0]
        assert_equal result['message'], 'Business Rules Violated - Group is required'
      ensure
        destroy_business_rule
        sample_ticket&.destroy
      end

      it 'should not update ticket if br validation failed and render private api br errors' do
        create_business_rule
        sample_ticket = create_ticket(ticket_params_hash)
        expect(EmailNotification).to receive(:disable_notification)
        params_hash = ticket_params_hash.merge(group_id: nil)
        allow(controller).to receive(:private_ember_create_or_update?).and_return(true)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false', disable_notification: true },  params_hash.except(:tags))
        resp = JSON.parse(response.body)
        expect(resp['errors'][0]['message']).to eq('Business Rules Violated')
        expect(resp['errors'][0]['description']['field_is_mandatory']).to eq('group')
        assert_response 400
      end

      it 'should update ticket fields without bypassing mandatory fields check with business rules' do
        create_business_rule
        sample_ticket = create_ticket(ticket_params_hash)
        params_hash = ticket_params_hash
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
        assert_response 200
      ensure
        destroy_business_rule
        sample_ticket&.destroy
      end

    end

    context 'public API update the status with default resolution rules' do
      before(:each) do
        stub_public_api
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        # Create business rule to mandate resolution notes for resolved/closed status
        create_resolution_business_rule
      end

      after(:each) do
        destroy_business_rule
      end

      it 'should not update the status(close) with if resolution business rules are not satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, resolution: false })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 5 } )
        assert_response 400
        result = JSON.parse(response.body)
        assert result['errors'][0]['code'] == 'invalid_value'
        assert_equal result['errors'][0]['message'], 'Business Rules Violated - Resolution Note is required'
      end

      it 'should update the status(close) with if resolution business rules are satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id, resolution_notes: 'Resolution notes' })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 5 } )
        assert_response 200
        test_tkt.reload
        assert test_tkt.status == 5
      end

      it 'should not update the status(resolved) with if resolution business rules are not satisfieds' do
        test_tkt = create_ticket({ status: 1, source: 2, resolution: false })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 4 } )
        assert_response 400
        result = JSON.parse(response.body)
        assert result['errors'][0]['code'] == 'invalid_value'
        assert_equal result['errors'][0]['message'], 'Business Rules Violated - Resolution Note is required'
      end

      it 'should update the status(resolved) with if resolution business rules are satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id, resolution_notes: 'Resolution notes' })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 4 } )
        assert_response 200
        test_tkt.reload
        assert test_tkt.status == 4
      end
    end

    context '#valid_after_ui_br_exclusion?' do
      it 'unmandates ticket field which is mandate wrt business rule' do

        custom_field = create_custom_field_ticket('text_custom_field', :text)
        custom_field.required
        custom_field.save
        create_business_rule( rule_data: { "action_data": { "action": [{ "name": ['text_custom_field'], "property": 'unmandate' }] }, "condition_data": { "all": nil } })
        params = { description: 'Details about the issue...',
                   subject: 'Support Needed...',
                   email: 'tom@outerspace.com',
                   priority: 1,
                   status: 2,
                   cc_emails: ['tom@outerspace.com'] }
        post :create, construct_params(params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        custom_field.destroy
      end
    end

    context 'private tickets put API' do
      before(:each) do
        stub_private_api
        # Create business rule to mandate resolution notes for resolved/closed status
        create_resolution_business_rule
      end

      after(:each) do
        destroy_business_rule
      end

      it 'should update subject for incident from ember' do
        sample_ticket = create_ticket({ status: 1, source: 2 })
        params_hash = { subject: Faker::Name.name }
        account.ticket_fields.all_custom_fields.destroy_all
        Workspace.primary_workspace.clear_ticket_fields_from_cache
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['subject']).to eql(params_hash[:subject])
      end

      it 'should clear resolution notes cache when subject is updated' do
        sample_ticket = create_ticket({ status: 1, source: 2 })
        resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
          account_id: Account.current.id,
          ticket_display_id: sample_ticket.display_id
        }
        BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution"}')
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
        params_hash = { subject: Faker::Name.name }
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash)
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
      end

      it 'should clear resolution notes cache when description is updated' do
        sample_ticket = create_ticket({ status: 1, source: 2 })
        resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
          account_id: Account.current.id,
          ticket_display_id: sample_ticket.display_id
        }
        BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution"}')
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
        params_hash = { description: Faker::Lorem.paragraph }
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash)
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
      end

      it 'should clear resolution notes cache for all languages when subject is updated' do
        sample_ticket = create_ticket({ status: 1, source: 2 })
        resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
          account_id: Account.current.id,
          ticket_display_id: sample_ticket.display_id
        }
        BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution in english"}')
        BaseRedis.add_to_hash(resolution_notes_key, 'fr', '{"generated_text":"test resolution in french"}')
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
        expect(BaseRedis.get_full_hash(resolution_notes_key)['fr']).to be_present
        params_hash = { subject: Faker::Name.name }
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash)
        expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
        expect(BaseRedis.get_full_hash(resolution_notes_key)['fr']).to be_nil
      end

      it 'should update ticket with comma seperated tag values ' do
        sample_ticket = fetch_ticket
        tags = ["#{Faker::Name.name},#{Faker::Name.name}"]
        params_hash = update_ticket_params_hash.merge(tags: tags)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['tags']).to eql(tags)
      end

      it 'should update requested_for_id for SR from ember' do
        sample_ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
        requested_for_id = @account.users.first.id
        params_hash = { requested_for_id: requested_for_id }
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['requested_for_id']).to eql(requested_for_id)
      end

      it 'should update ticket with WLM planned_end_date field' do
        enable_workload_management
        sample_ticket = create_ticket({ status: 1, source: 2 })
        planned_end_date = 2.business_days.from_now
        params_hash = { planned_end_date: planned_end_date }
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        disable_workload_management
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['planned_end_date'].to_time.strftime('%Y-%m-%d')).to eql(planned_end_date.strftime('%Y-%m-%d'))
      end

      it 'should update ticket with custom date field' do
        primary_ws = Workspace.primary_workspace
        primary_ws.clear_ticket_fields_from_cache
        date_only_field = create_custom_field('test_tkt_custom_dateonly_field', 'date', { date_only: true, workspace_id: Workspace.primary_workspace.display_id })
        sample_ticket = create_ticket({ status: 1, source: 2 })
        date = Time.zone.now.strftime('%Y-%m-%d')
        params_hash = { custom_fields: { date_only_field.api_name => date }}
        put :update, construct_params({ id: sample_ticket.display_id }, params_hash )
        result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['custom_fields']['test_tkt_custom_dateonly_field'].to_time.strftime('%Y-%m-%d')).to eql(date)
      ensure
        date_only_field&.destroy
      end

      it 'should Accept-Language in headers and translate the response' do
        set_authorization_nil
        @controller.request.headers['Accept-Language'] = 'de'
        sample_ticket = fetch_ticket
        put :update, construct_params({ id: sample_ticket.display_id }, { description: Faker::Lorem.paragraph, status: ::Ticket::TicketField::TicketStatus::PENDING } )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)['ticket']
        expect(response_hash['summary_status']['name']).to be_eql(I18n.t('pending'))
      end

      it 'should not update the status(close) with if resolution business rules are not satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, resolution: false })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 5 } )
        assert_response 400
        result = JSON.parse(response.body)
        assert result['errors'][0]['code'] == 'invalid_value'
        assert_equal result['errors'][0]['message'], 'Business Rules Violated - Resolution Note is required'
      end

      it 'should update the status(close) with if resolution business rules are satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id, resolution_notes: 'Resolution notes' })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 5 } )
        assert_response 200
        test_tkt.reload
        assert test_tkt.status == 5
      end

      it 'should not update the status(resolved) with if resolution business rules are not satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, resolution: false })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 4 } )
        assert_response 400
        result = JSON.parse(response.body)
        assert result['errors'][0]['code'] == 'invalid_value'
        assert_equal result['errors'][0]['message'], 'Business Rules Violated - Resolution Note is required'
      end

      it 'should update the status(resolved) with if resolution business rules are satisfied' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id, resolution_notes: 'Resolution notes' })
        put :update, construct_params({ id: test_tkt.display_id }, { status: 4 } )
        assert_response 200
        test_tkt.reload
        assert test_tkt.status == 4
      end
    end

    context 'Private Api Resolution Summary - Agent should able to' do

      before(:each) do
        agent = add_test_agent
        @test_tkt = create_ticket({ status: 1, source: 2, responder_id: agent.id, resolution_notes: 'Resolution notes' })
        @test_tkt.reload
      end

      it 'add Resolution Notes' do
        stub_private_api
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        agent = add_test_agent
        test_tkt1 = create_ticket({ status: 1, source: 2, responder_id: agent.id })
        put :update, construct_params({ id: test_tkt1.display_id }, { resolution_notes: '<div>Resolution Notes</div>'} )
        response_hash = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(response_hash['ticket']['resolution_notes']['notes_html']).to be_eql('<div>Resolution Notes</div>')
      end

      it 'update the Resolution Notes' do
        stub_private_api
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        put :update, construct_params({ id: @test_tkt.display_id }, { resolution_notes:  '<div>Resolution Notes Updated</div>'} )
        @test_tkt.reload
        response_hash = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(@test_tkt.resolution_notes.notes).to be_eql('Resolution Notes Updated')
        expect(@test_tkt.resolution_notes.notes_html).to be_eql('<div>Resolution Notes Updated</div>')
        expect(@test_tkt.resolution_notes.user_id).to be_eql(User.current.id)
        expect(response_hash['ticket']['resolution_notes']['notes_html']).to be_eql('<div>Resolution Notes Updated</div>')
      end

      it 'delete the Resolution Notes' do
        stub_private_api
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        put :update, construct_params({ id: @test_tkt.display_id }, { resolution_notes:  nil} )
        response_hash = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(response_hash['ticket']['resolution_notes']).to be_eql(nil)
      end

    end

    context 'test global date fields in different timezones' do
      let(:global_date_field) do
        create_custom_field('Global date', 'date', { date_only: true, workspace_id: 1 })
      end

      let(:global_date_time_field) do
        create_custom_field('Global date time', 'date', { date_only: false, workspace_id: 1 })
      end

      before(:each) do
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      end

      before_all do
        @current_user = FactoryBot.create(:user, time_zone: 'Chennai')
        @current_user.make_current
      end

      it 'should show the date value properly when user is in GMT- timezones' do
        Timecop.freeze(Time.zone.parse('2024-06-15 12:00:00')) do
          global_field_name = global_date_field.name.gsub(/_.*\z/, '')
          allow_any_instance_of(Workspace).to(receive(:ticket_date_fields_column_to_config_from_cache).and_return({"#{global_date_field.prefered_ff_col}" => true}))
          submitted_date = Time.zone.today.to_s
          test_ticket = create_ticket({status: 1, source: 2, custom_field: { "#{global_date_field.name}" => submitted_date } })

          allow(@current_user).to(receive(:time_zone)).and_return('Midway Island')
          get :show, controller_params({ id: test_ticket.display_id })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['ticket']['custom_fields'][global_field_name]).to(eql(submitted_date))
        end
      end

      it 'should show the date time field properly with applying timezone' do
        Timecop.freeze(Time.zone.parse('2024-06-15 14:30:00')) do
          global_field_name = global_date_time_field.name.gsub(/_.*\z/, '')
          allow_any_instance_of(Workspace).to(receive(:ticket_date_fields_column_to_config_from_cache).and_return({"#{global_date_time_field.prefered_ff_col}" => false}))

          date = DateTime.now.in_time_zone(@current_user.time_zone)
          test_tkt = create_ticket({status: 1, source: 2, custom_field: { "#{global_date_time_field.name}" => date } })

          allow(@current_user).to(receive(:time_zone)).and_return('Midway Island')
          get :show, controller_params({ id: test_tkt.display_id })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          formatted_date = DateTime.parse(date.to_s).utc.strftime('%Y-%m-%dT%H:%M:%SZ')
          expect(parsed_response['ticket']['custom_fields'][global_field_name]).to(eql(formatted_date))
        end
      end
    end
  end

  describe 'ESM Index API Case' do
    def wrap_cname(params)
      { ticket: params }
    end

    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @new_ws = create_workspaces
      @primary_ws.make_current
      create_ticket(workspace_id: @new_ws.display_id)
      create_ticket(workspace_id: @primary_ws.display_id)
      test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties])
      @lookup_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      @ws_info = {
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      @account.clear_cache
    end

    before(:each) do

      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id]})
    end

    context 'ESM archived ws' do

    end
  end

  describe 'ESM Ticket Show' do

    before_all do
      @global_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_workspace = Workspace.primary_workspace
      @secondary_workspace = create_workspaces
      @sd_agent_role = @account.roles.find_by(name: 'IT Agent')
      @restricted_group_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] }, { workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] } ])
      @unrestricted_group_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] }, { workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] } ])
      @primary_ws_restricted_group = create_group_with_agents(@account, {workspace_id: @primary_workspace.display_id, restricted: true, leader_list: [@restricted_group_agent.id], agent_list: [@restricted_group_agent.id]})
      @primary_ws_nonrestricted_group = create_group_with_agents(@account, {workspace_id: @primary_workspace.display_id, agent_list: [@unrestricted_group_agent.id]})
      @secondary_ws_restricted_group = create_group_with_agents(@account, {workspace_id: @secondary_workspace.display_id, restricted: true, leader_list: [@restricted_group_agent.id], agent_list: [@restricted_group_agent.id]})
      @secondary_ws_nonrestricted_group = create_group_with_agents(@account, {workspace_id: @secondary_workspace.display_id, agent_list: [@unrestricted_group_agent.id]})
      @primary_workspace.make_current
      @primary_ws_restricted_group_ticket = create_ticket({ workspace_id: @primary_workspace.display_id }, @primary_ws_restricted_group)
      @primary_ws_unrestricted_group_ticket = create_ticket({ workspace_id: @primary_workspace.display_id }, @primary_ws_nonrestricted_group)
      @secondary_ws_restricted_group_ticket = create_ticket({ workspace_id: @secondary_workspace.display_id }, @secondary_ws_restricted_group)
      @secondary_ws_unrestricted_group_ticket = create_ticket({ workspace_id: @secondary_workspace.display_id }, @secondary_ws_nonrestricted_group)
    end

    after(:all) do
      workspaces = [@secondary_workspace]
      workspaces.map { |workspace| workspace.tickets.map(&:destroy) }
      workspaces.map(&:destroy)
    end

    it 'should show ticket assigned to restricted group if ticket is part of group in primary workspace' do
      login_as(@restricted_group_agent)
      get :show, controller_params(id: @primary_ws_restricted_group_ticket.display_id)
      expect(response.status).to eq(200)
    end

    it 'should show ticket assigned to restricted group if ticket is part of group in secondary workspace' do
      login_as(@restricted_group_agent)
      get :show, controller_params(id: @secondary_ws_restricted_group_ticket.display_id)
      expect(response.status).to eq(200)
    end

    it 'should not show ticket assigned to restricted group if agent is not part of restricted group in primary workspace' do
      login_as(create_dummy_customer)
      get :show, controller_params(id: @primary_ws_restricted_group_ticket.display_id)
      expect(response.status).to eq(403)
    end

    it 'should not show ticket assigned to restricted group if agent is not part of restricted group in secondary workspace' do
      login_as(create_dummy_customer)
      get :show, controller_params(id: @secondary_ws_restricted_group_ticket.display_id)
      expect(response.status).to eq(403)
    end

    context 'Ticket Skills related spec - Freddy' do
      before do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
        @skill = account.skills.new(intent: 'issue', entities: 'macbook, window, laptop', name: 'issue | macbook, window, laptop')
        @skill.save
        role = create_role( { name: Faker::Name.name, privilege_list: %w(view_tickets manage_tickets)})
        test_agent = add_agent(@account, active: 1, role_ids: [role.id])
        login_as(test_agent)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')
      end

      it 'should show ticket skill in private api show', testID: %w(61759143, 61759144, 61759145) do
        stub_private_api
        test_ticket = create_ticket
        test_ticket.skill_id = @skill.id
        test_ticket.save
        get :show, controller_params(id: test_ticket.display_id, include: 'skill')
        response = JSON.parse(@response.body)
        expect(response['ticket']['skill']['id']).to eq(@skill.id)
        expect(response['ticket']['skill']['intent']).to eq(@skill.intent)
        expect(response['ticket']['skill']['entities']).to eq(@skill.entities)
        expect(@response.status).to eq(200)
      ensure
        stub_private_api
      end

      it 'should show ticket skill as null in private api show if no skill is associated to ticket', testID: '61759146' do
        stub_private_api
        test_ticket = create_ticket
        test_ticket.summary_info = {}
        test_ticket.save
        get :show, controller_params(id: test_ticket.display_id, include: 'skill')
        response = JSON.parse(@response.body)
        expect(response['ticket']['skill']).to be_empty
        expect(@response.status).to eq(200)
      ensure
        stub_private_api
      end

      it 'should show ticket skill as null in private api show if associated skill is deleted' do
        stub_private_api
        test_ticket = create_ticket
        test_ticket.skill_id = @skill.id
        test_ticket.save
        test_ticket.skill_id = Faker::Number.number
        test_ticket.save
        get :show, controller_params(id: test_ticket.display_id, include: 'skill')
        response = JSON.parse(@response.body)
        expect(response['ticket']['skill']).to be_empty
        expect(@response.status).to eq(200)
      ensure
        stub_private_api
      end

      it 'should push the skill data to central as model changes' do
        stub_private_api
        test_ticket = create_ticket
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          test_ticket.skill_id = @skill.id
          test_ticket.save
        end
        v2_params = FreshPipe.jobs.filter_map do |x|
          x.deep_symbolize_keys if x['args'][0]['version'] == 2
        end
        v2_params = v2_params.detect { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }[:args][0][:params]
        v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        v2_response = v2_obj.safe_send(:build_payload, v2_params)
        model_changes = v2_response.dig(:payload, :changes, :model_changes)
        expect(model_changes[:skill_id].present?).to be(true)
        expect(model_changes[:skill_id]).to eql(['*', @skill.id])
        expect(model_changes[:skill_name]).to eql(['none', @skill.name])
      ensure
        stub_private_api
      end
    end
  end

  describe 'MSP Ticket Show', account_mode: :msp do
    let(:group) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:role) { create_role({privilege_list: [:manage_tickets]}) }
    let(:user) { add_test_agent(@account, ws_info) }

    before do
      login_as(user)
    end

    context 'when ticket does not belong to any group' do
      let(:ticket) { create_ticket }

      context 'when agent has access across entire helpdesk' do
        let(:ws_info) do
          {
            role: role.id,
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ]
          }
        end

        it 'should show ticket' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when agent has access to all his member groups' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [group.id], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']  }] }
            ]
          }
        end

        it 'throws forbidden error' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when agent has access to specified groups' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [group.id], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group.id }] }
            ]
          }
        end

        it 'throws forbidden error' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when agent has access to assigned items' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']  }] }
            ]
          }
        end

        context 'when ticket is not assigned to agent' do
          let(:ticket) { create_ticket }

          it 'throws forbidden error' do
            get :show, controller_params(id: ticket.display_id)
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to agent' do
          let(:ticket) { create_ticket(responder_id: user.id) }

          it 'should show ticket' do
            get :show, controller_params(id: ticket.display_id)
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    context 'when ticket belongs to a group' do
      let(:ticket) { create_ticket({}, group) }

      context 'when agent has access across entire helpdesk' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ]
          }
        end

        it 'should show ticket' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when agent has access to all his member groups' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [group.id], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']  }] }
            ]
          }
        end

        it 'should show ticket' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when agent has access to specified groups' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [group.id], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group.id }] }
            ]
          }
        end

        it 'should show ticket' do
          get :show, controller_params(id: ticket.display_id)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when agent has access to assigned items' do
        let(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']  }] }
            ]
          }
        end

        context 'when ticket is not assigned to agent' do
          let(:ticket) { create_ticket({}, group) }

          it 'throws forbidden error' do
            get :show, controller_params(id: ticket.display_id)
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to agent' do
          let(:ticket) { create_ticket({ responder_id: user.id }, group) }

          it 'should show ticket' do
            get :show, controller_params(id: ticket.display_id)
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end
  end

  describe '#Delete Forever case' do

    before(:each) do
      stub_private_api
    end

    it 'should delete the archived tickets forever' do
      test_tkt = create_ticket({status: 5})
      tkt_id = test_tkt.id
      stub_archived_lego_record(tkt_id)
      arch_tkt = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
      Sidekiq::Testing.inline! do
        delete 'delete_forever', params: {'ids': "#{arch_tkt.display_id}", 'archived': true }, format: :json
      end
      expect { arch_tkt.reload }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'should delete the tickets forever' do
      del_tic1 = create_ticket(deleted: true)
      del_tic2 = create_ticket(deleted: true)
      del_tic3 = create_ticket(deleted: true)
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(response).to have_http_status(204)
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end

    it 'should not delete the tickets forever when tickets count greater than 100' do
      id = '1234'
      ids = id.dup
      101.times { |n| ids << ",#{n}" }
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: ids)
      end
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should delete tickets forever when agent have group tickets permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 2)
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end

    it 'should delete tickets forever when agent have assiged tickets scope permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 4)
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end

    it 'should delete only soft deleted tickets during delete forever' do
      del_tic1 = create_ticket(deleted: true)
      del_tic2 = create_ticket
      del_tic3 = create_ticket
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(response).to have_http_status(207)
      response_hash = parse_response(response.body)
      expect(response_hash['success']).to eql('partial')
      expect(response_hash['total_count']).to be(3)
      expect(response_hash['success_count']).to be(1)
      expect(response_hash['failed_count']).to be(2)
      expect(response_hash['failed_count']).to be(2)
      expect(response_hash['errors'][0]['ids']).to eql([del_tic2.display_id, del_tic3.display_id])
      expect(response_hash['errors'][0]['code']).to eql('access_denied')
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_eql(del_tic2)
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_eql(del_tic3)
    end

    it 'should enqueue ticket delete forever job' do
      Sidekiq::Worker.clear_all
      del_tic1 = create_ticket(deleted: true)
      del_tic2 = create_ticket(deleted: true)
      del_tic3 = create_ticket(deleted: true)
      Sidekiq::Testing.fake! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size).to be_eql(1)
    end

    it 'should enqueue delete forever job when agent have group tickets permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 2)
      Sidekiq::Worker.clear_all
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.fake! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size).to be_eql(1)
    end

    it 'should enqueue delete forever job when agent have assiged tickets scope permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 4)
      Sidekiq::Worker.clear_all
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.fake! do
        delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size).to be_eql(1)
    end
  end

  describe '#Empty trash' do
    it 'should delete the tickets in the trash' do
      del_tic1 = create_ticket(deleted: true)
      del_tic2 = create_ticket(deleted: true)
      del_tic3 = create_ticket
      Sidekiq::Testing.inline! do
        delete :empty_trash, format: :json
      end
      expect(response).to have_http_status(204)
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_eql(del_tic3)
    end

    it 'should delete the tickets in the trash when agent has group ticket permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 2)
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.inline! do
        delete :empty_trash, format: :json
      end
      expect(response).to have_http_status(204)
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end

    it 'should delete the tickets in the trash when agent has assigned ticket permission' do
      params = ticket_params_hash.merge(deleted: true)
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 4)
      del_tic1 = create_ticket(params)
      del_tic2 = create_ticket(params)
      del_tic3 = create_ticket(params)
      Sidekiq::Testing.inline! do
        delete :empty_trash, format: :json
      end
      expect(response).to have_http_status(204)
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end

    it 'should partially delete the tickets in the trash when user does not have delete ticket permission' do
      params = ticket_params_hash
      @create_group ||= create_group_with_agents(@account, agent_list: [agent.id])
      agent = Agent.find_by(user_id: @agent.id)
      agent.update(scopes: 2)
      del_tic1 = create_ticket(params)
      del_tic1.update(group_id: @create_group.id)
      del_tic2 = create_ticket(params)
      del_tic2.update(group_id: @create_group.id)
      user = User.where("id != #{agent.id} ").first || add_new_user(@account)
      del_tic3 = create_ticket(params)
      del_tic3.update(responder_id: user.id)
      delete :destroy, construct_params({id: del_tic1.display_id, version: 'private'})
      delete :destroy, construct_params({id: del_tic2.display_id, version: 'private'})
      delete :destroy, construct_params({id: del_tic3.display_id, version: 'private'})
      Sidekiq::Testing.inline! do
        delete :empty_trash, format: :json
      end
      expect(response).to have_http_status(204)
      expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
      expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
    end
  end

  describe '#Ticket List view prefernces' do
    before(:each) do
      stub_private_api
    end

    context 'ember enabled scenario' do

      it 'should set view preference as table view' do
        put :set_view_preference, construct_params({ view_preference: 'table'})
        expect(response).to have_http_status(204)
        expect(@agent.reload.ticket_ui_preference.to_s).to eql('table')
      end

      it 'should set view preference as compact view' do
        put :set_view_preference, construct_params({ view_preference: 'compact'})
        expect(response).to have_http_status(204)
        expect(@agent.reload.ticket_ui_preference.to_s).to eql('compact')
      end

      it 'should set view preference as card view' do
        put :set_view_preference, construct_params({ view_preference: 'card'})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body).symbolize_keys
        expect(response_data[:code]).to eql('bad_request')
        expect(response_data[:message]).to eql('Bad Request')
      end

      it 'should render bad request error if view preference is not passed in params' do
        put :set_view_preference, construct_params({})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body).symbolize_keys
        expect(response_data[:code]).to eql('bad_request')
        expect(response_data[:message]).to eql('Bad Request')
      end
    end
  end

  describe '#create backdated tickets' do
    before do
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
      allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    end

    it 'should create ticket with backdated created_at value' do
      params = ticket_params_hash.merge(created_at:'2022-10-15T12:14:47Z', updated_at:'2022-10-20T11:05:12Z', status:2)
      post :create, construct_params({}, params)
      response_hash = JSON.parse(response.body)
      tkt = Helpdesk::Ticket.find_by(display_id: response_hash['ticket']['id'])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(tkt.ticket_states['created_at'].try(:iso8601)).to eql(params[:created_at])
      expect(response_hash['ticket']['created_at']).to eql(params[:created_at])
      expect(response_hash['ticket']['updated_at']).to eql(params[:updated_at])
    ensure
      tkt&.destroy
    end

    it 'should create ticket with backdated resolved_at value' do
      params = ticket_params_hash.merge(created_at: '2022-10-15T12:14:47Z', updated_at:'2022-10-30T11:05:12Z', resolved_at:'2022-10-25T11:05:12Z', status:4)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      response_hash = JSON.parse(response.body)
      tkt = Helpdesk::Ticket.find_by(display_id: response_hash['ticket']['id'])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(tkt.ticket_states['created_at'].try(:iso8601)).to eql(params[:created_at])
      expect(tkt.ticket_states['resolved_at'].try(:iso8601)).to eql(params[:resolved_at])
      expect(response_hash['ticket']['created_at']).to eql(params[:created_at])
      expect(response_hash['ticket']['updated_at']).to eql(params[:updated_at])
    ensure
      tkt&.destroy
    end

    it 'should create ticket with backdated closed_at value' do
      params = ticket_params_hash.merge(created_at:'2022-10-15T12:14:47Z', closed_at:'2022-10-25T11:05:12Z', status:5)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      response_hash = JSON.parse(response.body)
      tkt = Helpdesk::Ticket.find_by(display_id: response_hash['ticket']['id'])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(tkt.ticket_states['created_at'].try(:iso8601)).to eql(params[:created_at])
      expect(tkt.ticket_states['closed_at'].try(:iso8601)).to eql(params[:closed_at])
      expect(response_hash['ticket']['created_at']).to eql(params[:created_at])
    ensure
      tkt&.destroy
    end

    it 'should create ticket with closed_at date and resolved_at date based on ticket create params' do
      params = ticket_params_hash.merge(created_at: '2022-10-15T12:14:47Z', closed_at: '2022-10-25T11:05:12Z', resolved_at: '2022-10-25T11:04:12Z', status: 5)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      response_hash = JSON.parse(response.body)
      tkt = Helpdesk::Ticket.find_by(display_id: response_hash['ticket']['id'])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(tkt.ticket_states['created_at'].try(:iso8601)).to eql(params[:created_at])
      expect(tkt.ticket_states['closed_at'].try(:iso8601)).to eql(params[:closed_at])
      expect(tkt.ticket_states['resolved_at'].try(:iso8601)).to eql(params[:resolved_at])
    end

    it 'should not create ticket with created_at greater than updated_at' do
      params = ticket_params_hash.merge(created_at:'2023-10-15T12:14:47Z', updated_at:'2022-10-20T11:05:12Z', status:2)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not create ticket with created_at greater than current time' do
      params = ticket_params_hash.merge(created_at:"#{Time.now.next_month.utc}", updated_at:'2022-10-20T11:05:12Z', status:2)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not create ticket with backdated date for non admin user' do
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
      allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
      params = ticket_params_hash.merge(created_at: '2022-10-15T12:14:47Z', updated_at: '2022-10-20T11:05:12Z', resolved_at: '2022-10-25T11:05:12Z', status:4)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  describe '#Quick assign' do

    before(:each) do
      stub_private_api
    end

    it 'should quick update status for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 3, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.status).to be(3)
      expect(response_data['success']).to be_truthy
    ensure
      test_ticket&.destroy
    end

    it 'should not quick update invalid status for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 1000, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.status')))
    ensure
      test_ticket&.destroy
    end

    it 'should quick update priority for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 1, assign: 'priority', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.priority).to be(1)
      expect(response_data['success']).to be_truthy
    ensure
      test_ticket&.destroy
    end

    it 'should not quick update invalid priority for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 1000, assign: 'priority', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['failed_flash'][0]).to eql(I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.priority')))
      expect(response_data['success']).to be_falsy
    ensure
      test_ticket&.destroy
    end

    it 'should quick update group for ticket' do
      test_ticket = fetch_ticket
      group_id = create_group(@account).id
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group_id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.group_id).to eql(group_id)
      expect(test_ticket.responder_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not quick update invalid group for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 999, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('cmdb.contract.invalid_group_id'))
    ensure
      test_ticket&.destroy
    end

    it 'should quick update agent for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not quick update invalid agent for ticket' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 999, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('itil.change.tasks.invalid_agent'))
    ensure
      test_ticket&.destroy
    end

    it 'should quick update group_agent for ticket with no agent and group' do
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.responder_id).to be_nil
      expect(test_ticket.group_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not update group_agent for ticket' do
      test_ticket = fetch_ticket
      group = create_group(@account)
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('cmdb.import.errors.agent_group_mismatch'))
    ensure
      test_ticket&.destroy
    end

    it 'should quick update group_agent for ticket with valid agent from group' do
      test_ticket = fetch_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      group.delete
      test_ticket&.destroy
    end

    it 'should not update group_agent for ticket with valid observer from the group' do
      test_ticket = fetch_ticket
      agent_id = @agent.id
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [agent_id])
      agentgroup = AgentGroup.find_by(user_id: agent_id, group_id: group.id)
      agentgroup.observer = true
      agentgroup.save!
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('cmdb.import.errors.agent_group_mismatch'))
    ensure
      group.delete
      agentgroup.delete if agentgroup
      test_ticket&.destroy
    end

    it 'should not update group_agent for ticket with mandatory group agent' do
      make_ticket_field('default_group', true)
      make_ticket_field('default_agent', true)
      test_ticket = fetch_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash'][0]).to eql(I18n.t('js_translations.ticket_table_ui.mandatory_group_error'))
      expect(response_data['failed_flash'][1]).to eql(I18n.t('js_translations.ticket_table_ui.mandatory_agent_error'))
    ensure
      make_ticket_field('default_group', false)
      make_ticket_field('default_agent', false)
      test_ticket&.destroy
    end

    it 'should quick update group_agent for ticket with mandatory group agent' do
      test_ticket = fetch_ticket
      make_ticket_field('default_group', true)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      make_ticket_field('default_group', false)
      group.delete
      test_ticket&.destroy
    end

    it 'should not update and close the ticket if closure rules are not satisfied' do
      Config.delete_all
      create_closure_rules
      test_ticket = create_ticket
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 5, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
    ensure
      test_ticket&.destroy
      destroy_closure_rules
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when closure rules are not satisfied' do
        before do
          create_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end

        after do
          destroy_closure_rules
        end

        let(:test_ticket) { create_ticket }

        # it 'should not update and close the ticket' do
        #   put :quick_assign, construct_params({id: test_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private'})
        #   expect(parsed_response['success']).to be_falsy
        # end
      end
    end

    # it 'should quick update and close the ticket if closure rules are satisfied' do
    #   Config.delete_all
    #   create_closure_rules
    #   timesheet_form_setup
    #   test_ticket = create_ticket
    #   time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
    #                                         workable_id: test_ticket.id,
    #                                         account_id: @account.id,
    #                                         billable: 1,
    #                                         note: Faker::Lorem.sentence(word_count: 3))
    #   time_sheet.save
    #   put :quick_assign, construct_params({id: test_ticket.display_id, value: 5, assign: 'status', version: 'private'})
    #   time_sheet&.destroy
    #   response_data = JSON.parse(response.body)
    #   expect(response_data['success']).to be_truthy
    #   expect(@account.tickets.find(test_ticket.id).status).to be(5)
    # ensure
    #   test_ticket&.destroy
    #   destroy_closure_rules
    # end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when closure rules are satisfied' do
        before do
          create_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          timesheet_form_setup
        end

        after do
          destroy_closure_rules
        end

        let(:test_ticket) { create_ticket }

        let!(:time_sheet) do
          FactoryBot.create(:time_sheet, user_id: @agent.id,
                            workable_id: test_ticket.id,
                            account_id: @account.id,
                            billable: 1,
                            note: Faker::Lorem.sentence(word_count: 3))
        end

        # it 'should quick update and close the ticket' do
        #   put :quick_assign, construct_params({id: test_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private'})
        #   expect(parsed_response['success']).to be_truthy
        #   expect(test_ticket.reload.status).to be(Ticket::TicketField::TicketStatus::CLOSED)
        # end
      end
    end

    it 'should throw mandatory field error while quick update status of the ticket' do
      field_alias = "multi_#{@account.id}"
      flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
        flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
        flexifield_alias: "#{field_alias}", flexifield_name: 'ffs_09',
        flexifield_coltype: 'text', account_id: @account.id)
      flexifield_def_entry.save
      custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
        name: "#{field_alias}", field_type: 'custom_text', required: true, visible_in_portal: true,
        required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: flexifield_def_entry.id)
      custom_field.save
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      @account.reload
      close_ticket = create_ticket({ status: 2, customField: {"#{field_alias}" => 1}})
      close_ticket.save
      put :quick_assign, construct_params({id: close_ticket.display_id, value: 5, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['failed_flash']).to include(I18n.t('closure_rules.ticket_errors.mandatory_fields'))
    ensure
      custom_field.destroy
      close_ticket&.destroy
    end

    it 'should quick update group_agent of the ticket when agent and group is mandated via business rules' do
      test_ticket = fetch_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'mandate'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
      expect(test_ticket.reload.responder_id).to eql(agent_id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      destroy_business_rule
      group.delete
      test_ticket&.destroy
    end

    # Quick update for tickets with business rule with conditions as mandatory, unmandatory, disable, enable, set populate, remove field
    it 'should throw mandatory field error while quick update group_agent of the ticket when business rule is madated' do
      test_ticket = create_ticket
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'mandate'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['errors'][0]['message']).to eql(I18n.t('js_translations.business_rules.error_messages.field_is_mandatory', label: 'Assigned to'))
    ensure
      destroy_business_rule
      test_ticket&.destroy
    end

    it 'quick update should throw field disabled error when group and agent field id disabled via business rule' do
      test_ticket = create_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'disable'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['errors'][0]['message']).to eql(I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: 'Assigned to'))
    ensure
      destroy_business_rule
      group.delete
    end

    it 'should quick update ticket when agent group fiels is unmandated via business rules' do
      test_ticket = create_ticket
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'unmandate'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
    ensure
      destroy_business_rule
    end

    it 'should quick update ticket when agent group field is removed via business rules' do
      test_ticket = create_ticket
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'remove'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
    ensure
      destroy_business_rule
    end

    it 'should quick update ticket when agent group field is set as populate via business rules' do
      test_ticket = create_ticket
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'populate'}]}, condition_data: {all: nil}}})
      put :quick_assign, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_truthy
    ensure
      destroy_business_rule
    end
  end

  describe '#Quick action' do

    before(:each) do
      stub_private_api
      # Create business rule to mandate resolution notes for resolved/closed status
      create_resolution_business_rule
    end

    after(:each) do
      destroy_business_rule
    end

    it 'should not update status without ticket privilege' do
      test_ticket = fetch_ticket
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      put :quick_action, construct_params({id: test_ticket.display_id, value: 3, assign: 'status', version: 'private'})
      expect(response).to have_http_status(403)
      expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
    ensure
      test_ticket&.destroy
    end

    it 'should update status without ticket privilege' do
      test_ticket = fetch_ticket
      lookup_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      @agent.ticket_personalised_columns_view.new(data_set: { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 5, lookup_field.field_display_name => lookup_field.id }}, filter_id: Wf::Filter.first.id, workspace_id: Workspace.primary_workspace_display_id)
      @agent.ticket_personalised_columns_view.first.save!
      put :quick_action, construct_params({id: test_ticket.display_id, value: 3, assign: 'status', include: 'stats', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      test_ticket.reload
      expect(test_ticket.status).to be(3)
    ensure
      test_ticket&.destroy
    end

    it 'should update status for ticket with invalid include' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 3, assign: 'status', include: 'test', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('include', :not_included, list: 'stats', code: :invalid_value)])
    ensure
      test_ticket&.destroy
    end

    it 'should not update status(closed) for ticket with resolution rule is enable' do
      test_ticket = create_ticket({ status: 1, source: 2, resolution: false })
      put :quick_action, construct_params({id: test_ticket.display_id, value: 5, assign: 'status', include: 'stats', version: 'private'})
      result = JSON.parse(response.body)
      assert result['errors'][0]['code'] == 'violated_business_rules'
      assert_equal result['errors'][0]['message'], 'Business Rules Violated'
    end

    it 'should update status(closed) for ticket with resolution rule is enable' do
      test_ticket = create_ticket({ responder_id: @agent.id, resolution_notes: 'Resolution notes' })
      put :quick_action, construct_params({id: test_ticket.display_id, value: 5, assign: 'status', include: 'stats', version: 'private'})
      assert_response 200
      test_ticket.reload
      assert test_ticket.status == 5
    end

    it 'should not update status(Resoelved) for ticket with resolution rule is enable' do
      test_ticket = create_ticket({ status: 1, source: 2, resolution: false })
      put :quick_action, construct_params({id: test_ticket.display_id, value: 4, assign: 'status', include: 'stats', version: 'private'})
      result = JSON.parse(response.body)
      assert result['errors'][0]['code'] == 'violated_business_rules'
      assert_equal result['errors'][0]['message'], 'Business Rules Violated'
    end

    it 'should update status(Resoelved) for ticket with resolution rule is enable' do
      test_ticket = create_ticket({ responder_id: @agent.id, resolution_notes: 'Resolution notes' })
      put :quick_action, construct_params({id: test_ticket.display_id, value: 4, assign: 'status', include: 'stats', version: 'private'})
      assert_response 200
      test_ticket.reload
      assert test_ticket.status == 4
    end

    it 'should not update invalid status for the  ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 1000, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.status')))
    ensure
      test_ticket&.destroy
    end

    it 'should update priority of the ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 1, assign: 'priority', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.priority).to be(1)
    ensure
      test_ticket&.destroy
    end

    it 'should not update invalid priority for the ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 1000, assign: 'priority', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.priority')))
    ensure
      test_ticket&.destroy
    end

    it 'should update group of the ticket' do
      test_ticket = fetch_ticket
      group_id = create_group(@account).id
      put :quick_action, construct_params({id: test_ticket.display_id, value: group_id, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.group_id).to eql(group_id)
      expect(test_ticket.responder_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not update invalid group for the ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 999, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('cmdb.contract.invalid_group_id'))
    ensure
      test_ticket&.destroy
    end

    it 'should update agent of the ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 0, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not update invalid agent for the ticket' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 0, sub_value: 999, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('itil.change.tasks.invalid_agent'))
    ensure
      test_ticket&.destroy
    end

    it 'should not update group_agent for the ticket with no agent and group access' do
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.responder_id).to be_nil
      expect(test_ticket.group_id).to be_nil
    ensure
      test_ticket&.destroy
    end

    it 'should not update group_agent for the ticket when agent does not belongs to the group' do
      test_ticket = fetch_ticket
      group = create_group(@account)
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('cmdb.import.errors.agent_group_mismatch'))
    ensure
      test_ticket&.destroy
    end

    it 'should update group_agent for the ticket when agent belongs to the group' do
      test_ticket = fetch_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      group.delete
      test_ticket&.destroy
    end

    it 'should not update group_agent for the ticket when agent is observer of the group' do
      test_ticket = fetch_ticket
      agent_id = @agent.id
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [agent_id])
      agentgroup = AgentGroup.find_by(user_id: agent_id, group_id: group.id)
      agentgroup.observer = true
      agentgroup.save!
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('cmdb.import.errors.agent_group_mismatch'))
    ensure
      group.delete
      agentgroup.delete if agentgroup
      test_ticket&.destroy
    end

    it 'should throw mandatory field error when group and agent value is nil' do
      make_ticket_field('default_group', true)
      make_ticket_field('default_agent', true)
      test_ticket = fetch_ticket
      put :quick_action, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(I18n.t('js_translations.ticket_table_ui.mandatory_group_error'))
      expect(response_data['errors'][1]['message']).to eql(I18n.t('js_translations.ticket_table_ui.mandatory_agent_error'))
    ensure
      make_ticket_field('default_group', false)
      make_ticket_field('default_agent', false)
      test_ticket&.destroy
    end

    it 'should not update group_agent for the ticket when agent group field is mandated' do
      test_ticket = fetch_ticket
      make_ticket_field('default_group', true)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: @agent.id, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.responder_id).to eql(@agent.id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      make_ticket_field('default_group', false)
      group.delete
      test_ticket&.destroy
    end

    context 'when account mode is MSP', account_mode: :msp do
      let!(:closure_rules) do
        FactoryBot.create(:config,
                         account_id: @account.id,
                         config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
                         config_type: ::Config::TYPES[:closure_rules_ticket],
                         created_at: Time.zone.now.to_f,
                         updated_at: Time.zone.now.to_f,
                         workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      let(:test_ticket) { create_ticket }

      # it 'should not update status and close the ticket if closure rules are not satisfied' do
      #   put :quick_action, construct_params({id: test_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private'})
      #   expect(parsed_response['success']).to be_falsy
      #   expect(parsed_response['errors'][0]['code']).to eql('violated_closure_rules')
      #   expect(parsed_response['errors'][0]['description'].values[0]).to eql(I18n.t('closure_rules.ticket_errors.check_ticket_time_tracker'))
      # end
    end

    # it 'should update status and close the ticket if closure rules are satisfied' do
    #   Config.delete_all
    #   timesheet_form_setup
    #   closure_rules = FactoryBot.build(:config,
    #                                 account_id: @account.id,
    #                                 config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
    #                                 config_type: ::Config::TYPES[:closure_rules_ticket],
    #                                 created_at: Time.zone.now.to_f,
    #                                 updated_at: Time.zone.now.to_f)
    #   closure_rules.save
    #   test_ticket = fetch_ticket
    #   time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
    #                                         workable_id: test_ticket.id,
    #                                         account_id: @account.id,
    #                                         billable: 1,
    #                                         note: Faker::Lorem.sentence(word_count: 3))
    #   time_sheet.save
    #   put :quick_action, construct_params({id: test_ticket.display_id, value: 5, assign: 'status', version: 'private'})
    #   closure_rules.destroy
    #   time_sheet&.destroy
    #   expect(response).to have_http_status(200)
    #   expect(@account.tickets.find(test_ticket.id).status).to be(5)
    # ensure
    #   test_ticket&.destroy
    # end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        timesheet_form_setup
      end
      let(:closure_rules) do
        FactoryBot.create(:config,
                          account_id: @account.id,
                          config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
                          config_type: ::Config::TYPES[:closure_rules_ticket],
                          created_at: Time.zone.now.to_f,
                          updated_at: Time.zone.now.to_f,
                          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      let(:test_ticket) { fetch_ticket }
      let!(:time_sheet) do
        FactoryBot.create(:time_sheet, user_id: @agent.id,
                         workable_id: test_ticket.id,
                         account_id: @account.id,
                         billable: 1,
                         note: Faker::Lorem.sentence(word_count: 3))
      end

      let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

      let(:ticket) { create_ticket(workspace_id: client.display_id) }

      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:user_role_attributes1) do
        [
          { role_id: agent_data_role1.id, workspace_id: client.display_id }
        ]
      end
      let(:user_role_attributes2) do
        [
          { role_id: agent_data_role1.id, workspace_id: client2.display_id }
        ]
      end
      let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
      let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      it 'should not update the ticket to a responder who does not have access to the client' do
        put :quick_action, construct_params({id: ticket.display_id, sub_value: agent2.id, assign: 'agent_group', version: 'private'})
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['message']).to eql("User does not have access to the workspace ID - #{ticket.workspace.display_id}")
      end

      it 'should update the ticket to a responder who has access to the client' do
        put :quick_action, construct_params({id: ticket.display_id, sub_value: agent1.id, assign: 'agent_group', version: 'private'})
        expect(response).to have_http_status(:ok)
        expect(ticket.reload.responder_id).to eql(agent1.id)
      end

      it 'should return error when user is not found in agents_from_cache' do
        invalid_user_id = @account.agents_from_cache.last.user_id + 100
        put :quick_action, construct_params({id: ticket.display_id, sub_value: invalid_user_id, assign: 'agent_group', version: 'private'})
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['message']).to eql('Not a valid Agent ID')
      end

      # it 'should update status and close the ticket if closure rules are satisfied' do
      #   put :quick_action, construct_params({id: test_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private'})
      #   expect(response).to have_http_status(200)
      #   expect(@account.tickets.find(test_ticket.id).status).to be(5)
      # end
    end

    context 'when account mode is ITSM' do
      let(:workspace) { Workspace.primary_workspace }
      let(:workspace2) { create_workspace({ primary: false }) }

      let(:ticket) { create_ticket(workspace_id: workspace.display_id) }

      let(:agent1) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace2.display_id }]}) }

      it 'should not update the ticket to a responder who does not have access to the client' do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)

        put :quick_action, construct_params({id: ticket.display_id, sub_value: agent1.id, assign: 'agent_group', version: 'private'})
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['message']).to eql("User does not have access to the workspace ID - #{ticket.workspace.display_id}")
        expect(ticket.reload.responder_id).to eq(nil)
      end
    end

    it 'should throw mandatory field error when changing the status from Open to Pending without filling mandatory field' do
      custom_field = create_custom_field_ticket('text_custom_field', :text)
      custom_field.required = true
      custom_field.save
      ticket = create_ticket({ status: 2})
      allow_any_instance_of(TicketFieldsValidation).to receive(:mandatory_fields_validation).and_return(false)
      put :quick_action, construct_params({id: ticket.display_id, value: 3, assign: 'status', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response_data['success']).to be_falsy
      expect(response_data['errors'][0]['code']).to eql('mandatory_field_missing')
      expect(response_data['errors'][0]['description'].values[0]).to eql(I18n.t('closure_rules.ticket_errors.mandatory_fields'))
      ticket.reload
      expect(ticket.status).to be_eql(2)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      custom_field.destroy
      ticket&.destroy
    end

    it 'should throw mandatory field error when agent and group fields are mandated in business rule' do
      test_ticket = fetch_ticket
      create_business_rule
      put :quick_action, construct_params({id: test_ticket.display_id, value: 0, sub_value: 0, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = response_data['errors'][0]
      expect(response_data['message']).to eql('Business Rules Violated')
      expect(response_data['description']['field_is_mandatory']).to eql('agent')
      expect(response_data['code']).to eql('violated_business_rules')
    ensure
      destroy_business_rule
      test_ticket&.destroy
    end

    it 'should throw error when agent and group fields while business rules validation on form submission' do
      test_ticket = fetch_ticket
      create_business_rule({flag: 15, rule_data: {action_data: {action: [{name: ['test message'], property: 'message'}]}, condition_data: {any: [{name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket'}, {name: 'email', value: @agent.email, operator: 'is', evaluate_on: 'current_user'}]}}})
      put :quick_action, construct_params({id: test_ticket.display_id, value: 3, assign: 'priority', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = response_data['errors'][0]
      expect(response_data['message']).to eql('Business Rules Violated')
      expect(response_data['code']).to eql('violated_business_rules')
      expect(response_data['description']['custom_validation']).to eql('test message')
    ensure
      destroy_business_rule
      test_ticket&.destroy
    end

    it 'should throw error when agent and group fields while fields are disbaled in business rules' do
      test_ticket = create_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule({rule_data: {action_data: {action: [{name: %w[responder_id group_id], property: 'disable'}]}, condition_data: {all: nil}}})
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = response_data['errors'][0]
      expect(response_data['message']).to eql('Business Rules Violated')
      expect(response_data['code']).to eql('violated_business_rules')
      expect(response_data['description']['field_is_disabled']).to eql('agent')
    ensure
      destroy_business_rule
      group.delete
    end

    it 'should throw error while updating priority of ticket when busines rule is set as populate' do
      test_ticket = fetch_ticket
      create_business_rule({rule_data: {action_data: {action: [{name: ['priority'], values: [1, 2], property: 'populate'}]}, condition_data: {all: nil}}})
      put :quick_action, construct_params({id: test_ticket.display_id, value: 3, assign: 'priority', version: 'private'})
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = response_data['errors'][0]
      expect(response_data['message']).to eql('Business Rules Violated')
      expect(response_data['code']).to eql('violated_business_rules')
      expect(response_data['description']['field_is_invalid']).to eql('priority')
    ensure
      destroy_business_rule
      test_ticket&.destroy
    end

    it 'should update agent_group of ticket when agent and group is manadted in business rule' do
      test_ticket = fetch_ticket
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule
      put :quick_action, construct_params({id: test_ticket.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group', version: 'private'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(test_ticket.reload.responder_id).to eql(agent_id)
      expect(test_ticket.group_id).to eql(group.id)
    ensure
      destroy_business_rule
      group.delete
      test_ticket&.destroy
    end
  end

  describe '#Ticket actions' do

    before_all do
      @account.features.priority_matrix.destroy
    end

    context 'move CTA BR execution' do
      it 'should not move if move CTA is disabled' do
        stub_public_api
        enable_esm
        give_access_for_workspaces
        @account.make_current
        ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})

        move_workspace = create_workspaces({name: 'Test_move_workspace', template_type: 1 })
        business_rule = create_business_rule({rule_data:
                                {
                                  "action_data": {
                                    "action": [
                                      {
                                        "name": [
                                          'move_entity_ws'
                                        ],
                                        "property": 'disable'
                                      }
                                    ]
                                  },
                                  "condition_data": {
                                    "all": nil
                                  }
                                },
                              form_type: 2,
                              workspace_id: 1
                             }
                             )
        primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
        primary_workspace.make_current
        allow(User).to receive(:current).and_return(@agent)
        allow(@agent).to receive(:privilege?).and_call_original
        allow(@agent).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
        put :move_workspace, construct_params({ticket: { ids: [ticket.display_id], workspace_id: move_workspace.display_id }, ids: ticket.display_id.to_s, version: 'private'})
        expect(response).to have_http_status(207)
        expect(JSON.parse(response.body)['errors'][0]).to eq({'message' => '1 or more business rules are preventing you from moving tickets.', 'ids' => [ticket.display_id], 'failed_count' => 1, 'code' => 'move_business_rules_violated'})
      ensure
        business_rule&.destroy!
        ticket&.destroy!
        move_workspace.destroy!
      end
    end

    it 'should move workspace' do
      enable_esm
      give_access_for_workspaces
      @account.make_current
      ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})

      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      move_workspace = create_workspaces({name: 'Test_move_workspace', template_type: 1 })
      primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      primary_workspace.make_current
      allow_any_instance_of(Workspace).to receive(:current).and_return(primary_workspace)
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      allow(User).to receive(:current).and_return(@agent)
      allow(@agent).to receive(:privilege?).and_call_original
      allow(@agent).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
      put :move_workspace, construct_params({ticket: { ids: ticket.display_id.to_s, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, ids: ticket.display_id.to_s, version: 'private'})
      expect(response).to have_http_status(204)
      put :move_workspace, construct_params({ticket: { ids: [ticket.display_id], workspace_id: move_workspace.display_id }, ids: ticket.display_id.to_s, version: 'private'})
      expect(response).to have_http_status(204)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
      put :move_workspace, construct_params({ticket: { ids: [ticket.display_id], workspace_id: move_workspace.display_id }, ids: [ticket.display_id], version: 'private'})
      expect(response).to have_http_status(204)
    ensure
      ticket&.destroy!
      move_workspace.destroy!
    end

    it 'should nullify archived field values in workspace A, when ticket is moved to another workspace B' do
      enable_esm
      give_access_for_workspaces
      @account.make_current
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      move_workspace = create_workspaces({name: 'Test_move_workspace', template_type: 1 })
      primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      primary_workspace.make_current
      field = create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], nil, primary_workspace.display_id)
      ticket = create_ticket({workspace_id: primary_workspace.display_id})
      ticket.custom_field = {field.name => 'Get Smart'}
      ticket.save
      field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
      field.save
      allow_any_instance_of(Workspace).to receive(:all_ticket_custom_fields).and_return([field])
      ticket.workspace_id = move_workspace.display_id
      ticket.save
      expect(ticket.reload.flexifield.send(field.column_name)).to be_nil
    ensure
      field.destroy
      ticket&.destroy!
      move_workspace.destroy!
    end

    it 'move workspace' do
      enable_move_ws_checks

      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      agent_group = @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
      params = { workspace_id: Workspace.primary_workspace_display_id, group_id: group.id, responder_id: agent_group.user_id }
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(params), params)
      assert_response 200
      expect(JSON.parse(response.body).keys.eql?(['ticket'])).to be true
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:errors).and_return({error: 'Not valid'})
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(params), params)
      assert_response 400
    ensure
      disable_move_ws_checks
      group&.destroy
      agent_group&.destroy
      ticket&.destroy
    end

    it 'should not sanitize ws paramaters if it is private api' do
      stub_private_api
      enable_move_ws_checks
      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      expect(controller).not_to receive(:sanitize_ws_move_parameters)
      ticket = create_ticket({ workspace_id: Workspace.primary_workspace_display_id, responder_id: @agent.id }, group)
      move_workspace = @account.workspaces.create({ name: 'Test move workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 0 })
      params = { workspace_id: move_workspace.display_id }
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(params), params)
      ticket.reload
      expect(ticket.group_id).to be_nil
      expect(ticket.responder_id).to be_nil
      expect(JSON.parse(response.body)['ticket']['workspace_id']).to eq(move_workspace.display_id)
      assert_response 200
    end

    it ' should not move workspace for invalid values' do
      enable_move_ws_checks

      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
      invalid_params = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, group_id: group.id , responder_id: @agent.id }
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(invalid_params), invalid_params)
      assert_response 400
      move_workspace = @account.workspaces.create({ name: 'Test move workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 0 })
      params = { workspace_id: move_workspace.display_id, group_id: group.id , responder_id: @agent.id }
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(params), params)
      assert_response 400
    ensure
      disable_move_ws_checks
      move_workspace&.destroy
      group&.destroy
      ticket&.destroy
    end

    it 'show validation for move workspace' do
      enable_move_ws_checks

      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
      invalid_params = { workspace_id: '#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}', group_id: '#{group.id}' , responder_id: '#{@agent.id}' }
      put :move_ws, construct_params({type: 'TICKET', id: ticket.display_id }.merge(invalid_params), invalid_params)
      assert_response 400
    ensure
      disable_move_ws_checks
      group&.destroy
      ticket&.destroy
    end

    it 'export activities' do
      Sidekiq::Testing.disable! do
        queue = Sidekiq::Queue.new('module_export')
        initial_size = queue.size
        get :export_activities, controller_params(id: fetch_ticket.display_id)
        final_size = queue.size
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(initial_size + 1).to eql(final_size)
      end
    end

    it 'read activities for content data content with next cursor' do
      activity_blank_content_with_next_cursor = [{ actor: { id: 467, name: 'some' },
                                                   content: 'dummy',
                                                   sub_contents: nil, created_at: '2023-07-03T12:47:29Z', before_time: nil, start_token: '1000' }]
      allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return(activity_blank_content_with_next_cursor)
      get :activities, controller_params(id: fetch_ticket.display_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res_body = JSON.parse(response.body)
      expect(res_body.dig('activities')).to be_present
      expect(res_body.dig('next_page_url').include?('start_token')).to be_truthy
    end

    it 'read activities for empty data content with next cursor' do
      activity_blank_content_with_next_cursor = [{ before_time: nil, start_token: '1000' }]
      allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return(activity_blank_content_with_next_cursor)
      get :activities, controller_params(id: fetch_ticket.display_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res_body = JSON.parse(response.body)
      expect(res_body.dig('activities')).to be_empty
      expect(res_body.dig('next_page_url').include?('start_token')).to be_truthy
    end

    it 'should not split ticket for non incoming note' do
      ticket = create_ticket(ticket_params_hash)
      note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 0)
      note.incoming = false
      note.save!
      post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not split ticket for view access agent in another custom workspace' do
      test_role1 = create_role(privilege_list: %w[merge_or_split_ticket view_tickets])
      test_role2 = create_role(privilege_list: [:manage_tickets])
      workspace1 = @account.workspaces.primary_workspace
      workspace2 = create_workspace
      ws_info = {
        workspace_info: [
          {workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles:[{role_id: test_role1.id}]},
          {workspace_id: workspace2.display_id, observer_of: [], member_of: [], roles:[{role_id: test_role2.id}]}
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      ticket = create_ticket({workspace_id: workspace2.display_id})
      note = create_note(user_id: agent.id, ticket_id: ticket.id, source: 2, incoming: 1)
      post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
      expect(response).to have_http_status(403)
    end

    it 'should split ticket for incoming note' do
      workspace = @account.workspaces.primary_workspace
      test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties merge_or_split_ticket])
      ws_info = {
        workspace_info: [
          { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      allow(controller).to receive(:api_current_user).and_return(agent)
      ticket = create_ticket({workspace_id: workspace.display_id})
      note = create_note(user_id: agent.id, ticket_id: ticket.id, source: 0, incoming: 1)
      post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(@response.body)
      expect(resp['ticket']['subject']).to eql(ticket.subject)
    ensure
      workspace.destroy
    end

    it 'should split ticket with attachment should create attachment mapping' do
      workspace = @account.workspaces.primary_workspace
      test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties merge_or_split_ticket])
      ws_info = {
        workspace_info: [
          { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      allow(controller).to receive(:api_current_user).and_return(agent)
      ticket = create_ticket({ workspace_id: workspace.display_id, ticket_type: 'Service Request' })
      note = create_note(user_id: agent.id, ticket_id: ticket.id, source: 0, incoming: 1)
      attachment = Helpdesk::Attachment.new({attachable_id: note.id, attachable_type: 'Helpdesk::Note', account_id: Account.current.id})
      attachment.save!
      post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
      expect(attachment.attachment_mapping.present?).to be(true)
    end

    it 'should list reply emails when personalized_email_replies feature disabled' do
      @account.features.personalized_email_replies.destroy if @account.features?(:personalized_email_replies)
      ticket = create_ticket(ticket_params_hash)
      get :list_reply_emails, controller_params(id:  ticket.display_id)
      resp = JSON.parse(@response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(resp['reply_emails']).to eql(ticket.account.reply_emails)
      expect(resp['selected_reply_email']).to eql(ticket.selected_reply_email)
    end

    it 'should list reply emails with personalized replies when personalized_email_replies feature enabled' do
      ticket = create_ticket(ticket_params_hash)
      @account.features.personalized_email_replies.create unless @account.features?(:personalized_email_replies)
      get :list_reply_emails, controller_params(id:  ticket.display_id)
      resp = JSON.parse(@response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(resp['reply_emails']).to eql(@account.reply_personalize_emails(ticket.agent_name))
      expect(resp['selected_reply_email']).to eql(ticket.friendly_reply_email_personalize(ticket.agent_name))
    end

    it 'should load miniature ticket details' do
       new_ticket = fetch_ticket
       3.times do
         create_note(user_id: @agent.id, ticket_id: new_ticket.id, source: 2)
       end
       get :load_miniature_ticket_details, controller_params(id: new_ticket.display_id, format: :json, order_by: 'asc')
       response_hash = JSON.parse(response.body)
       response_hash['ticket'].delete('created_at')
       expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
       expected_response = ::Ticket::TicketBlueprint.render_as_hash(new_ticket, view: :similar_incidents, select_fields: [:requester, :source, :description, :status, :assigned_to, :attachment, :conversations, :cloud_files, :user], limit: 3, order_by: 'asc', root: :ticket)
       expected_response[:ticket][:meta] = {'conversations_count' => new_ticket.conversation_without_meta_count, 'sorted_order' => 'asc', 'loaded_conversations' => 3}
       expect(response_hash.as_json).to eql(expected_response.as_json)
     end

    it 'should load miniature ticket details without notes' do
      new_ticket = fetch_ticket
      get :load_miniature_ticket_details, controller_params(id: new_ticket.display_id, limit: 2, format: :json, order_by: 'asc')
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['ticket']['notes'].count).to eq(0)
    end

    it 'should not load next and previous ticket for invalid ticket id  TC-61799970' do
      get :index, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      get :adjacent_tickets, controller_params(id: 'x')
      expect(response).to have_http_status(404)
    end

    it 'should throw access deniec when next and previous tickets are invalid' do
      test_tickets = tickets(2)
      deleted_ticket = test_tickets[0]
      deleted_ticket.deleted = true
      deleted_ticket.save!
      spam_ticket = test_tickets[0]
      spam_ticket.spam = true
      spam_ticket.save!
      get :index, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      get :adjacent_tickets, controller_params(id: deleted_ticket.display_id)
      expect(response).to have_http_status(403)
      get :adjacent_tickets, controller_params(id: spam_ticket.display_id)
      expect(response).to have_http_status(403)
    end

    it 'shows custom lookup field data for tickets with same field name in different workspaces' do
      stub_private_api

      @primary_ws = Workspace.primary_workspace
      @secondary_ws = create_workspaces(primary: false)

      bo_data = dummy_lego_entity_data
      identity_field = dummy_entity_field_data(name: 'identity', label: 'identity', type: 'TEXT', position: 2, hint: "#{bo_data['api_name']}::identity")
      bo_data['fields'] ||= [identity_field]

      test_bo_primary = create_business_object(bo_data.merge('workspace_id' => @primary_ws.display_id))
      test_bo_secondary = create_business_object(bo_data.merge('workspace_id' => @secondary_ws.display_id))
      lookup_value = record_stub.data[0].data[:bo_display_id]

      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(bo_data))

      allow_any_instance_of(Account).to receive_messages(ticket_lookup_field?: true, ticket_custom_lookup?: true)

      lookup_field_primary = create_ticket_lookup_field(data_source: "bo_#{test_bo_primary.id}", bo_id: test_bo_primary.id, workspace_id: @primary_ws.display_id)
      create_ticket_lookup_field(data_source: "bo_#{test_bo_secondary.id}", bo_id: test_bo_secondary.id, workspace_id: @secondary_ws.display_id)

      sample_ticket_primary = create_ticket(workspace_id: @primary_ws.display_id)
      create_ticket(workspace_id: @secondary_ws.display_id, requester_id: User.current.id)

      ticket_ids = [sample_ticket_primary.id]
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to receive(:get_listview).and_return(SearchClient::Response.new(req_client))
      allow_any_instance_of(PersonalisedColumnsViewConcern).to receive(:ws_ticket_lookup_fields).and_return([lookup_field_primary])

      sample_ticket_primary.additional_data.send("#{lookup_field_primary.prefered_ff_col}=", lookup_value)
      sample_ticket_primary.additional_data.save(validate: false)
      sample_ticket_primary.reload

      get :index, params: controller_params(workspace_id: @primary_ws.display_id)[:params]
      response_body = JSON.parse(response.body)
      expect(response_body['meta']['count']).to eq(1)
      display_id = response_body['tickets'][0]['display_id']
      ticket = account.tickets.find_by(display_id: display_id)

      expect(ticket.additional_data.send("#{lookup_field_primary.prefered_ff_col}")).to eq(lookup_value)
      expect(display_id).to eq(sample_ticket_primary.display_id)
    end

    it 'should throw access denied when tsf feature is disabled' do
      @account.features.ml_tfs.create.destroy
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      predicted_fields = {'group_id' => '2'}
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save
      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 403
    end

    it 'should throw access denied when tsf feature is disabled in multi workspace mode' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      predicted_fields = {'group_id' => '2'}
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save
      allow_any_instance_of(Account).to receive(:multi_workspace_mode).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 403
    end

    it 'should suggest tsf attributes with tsf feature' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      predicted_fields = {'group_id' => '2'}
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save
      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      expect(response.body).to match_json_expression(test_ticket.ml_tfs_attributes)
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'should not suggest tsf attributes with tsf feature and without suggestions' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return(nil)
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes = nil
      test_ticket.save
      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      expect(parsed_response['detected_languages']['ticket']).to be_nil
    ensure
      @account.features.ml_tfs.create.destroy
    end

    context 'tfs category related cases' do
      it 'should suggest tsf attributes for category fields with tsf feature' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'category' => category_field_choices.first[:value], 'sub_category' => category_field_choices.first[:nested_options].first[:value],
                             'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value] }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(response.body).to match_json_expression(test_ticket.ml_tfs_attributes)
        expect(parsed_response['fields'].key?('category')).to be_truthy
        expect(parsed_response['fields'].key?('sub_category')).to be_truthy
        expect(parsed_response['fields'].key?('item_category')).to be_truthy
      ensure
        @account.features.ml_tfs.create.destroy
      end

      it 'should not suggest tsf attributes for category fields when category is invalid' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'category' => Faker::Name.name, 'sub_category' => category_field_choices.first[:nested_options].first[:value],
                             'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value] }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(parsed_response['fields'].key?('category')).to be_falsey
        expect(parsed_response['fields'].key?('sub_category')).to be_falsey
        expect(parsed_response['fields'].key?('item_category')).to be_falsey
      ensure
        @account.features.ml_tfs.create.destroy
      end

      it 'should not suggest tsf attributes for category fields when first level category alone is not present in suggestion' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'sub_category' => category_field_choices.first[:nested_options].first[:value],
                             'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value] }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(parsed_response['fields'].key?('category')).to be_falsey
        expect(parsed_response['fields'].key?('sub_category')).to be_falsey
        expect(parsed_response['fields'].key?('item_category')).to be_falsey
      ensure
        @account.features.ml_tfs.create.destroy
      end

      it 'should suggest tsf attributes for only category field when sub category is invalid' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'category' => category_field_choices.first[:value], 'sub_category' => Faker::Name.name,
                             'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value] }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(parsed_response['fields'].key?('category')).to be_truthy
        expect(parsed_response['fields'].key?('sub_category')).to be_falsey
        expect(parsed_response['fields'].key?('item_category')).to be_falsey
      ensure
        @account.features.ml_tfs.create.destroy
      end

      it 'should suggest tsf attributes for only category field when sub category is not present' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'category' => category_field_choices.first[:value], 'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value] }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(parsed_response['fields'].key?('category')).to be_truthy
        expect(parsed_response['fields'].key?('sub_category')).to be_falsey
        expect(parsed_response['fields'].key?('item_category')).to be_falsey
      ensure
        @account.features.ml_tfs.create.destroy
      end

      it 'should suggest tsf attributes for category field and sub_category when item category is invalid' do
        @account.features.ml_tfs.create
        allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_ticket = create_ticket
        test_ticket.show_ml_tfs = true
        category_field_choices = current_account.shared_picklist_value_from_cache
        predicted_fields = { 'category' => category_field_choices.first[:value], 'sub_category' => category_field_choices.first[:nested_options].first[:value],
                             'item_category' => Faker::Name.name }
        test_ticket.ml_tfs_attributes[:fields] = predicted_fields
        test_ticket.save
        get :field_suggestion, controller_params(id: test_ticket.display_id)
        assert_response 200
        expect(parsed_response['fields'].key?('category')).to be_truthy
        expect(parsed_response['fields'].key?('sub_category')).to be_truthy
        expect(parsed_response['fields'].key?('item_category')).to be_falsey
      ensure
        @account.features.ml_tfs.create.destroy
      end

    end

    it 'should throw access denied for field_suggestion API if account tfs config is not enabled' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_ticket = create_ticket
      get :field_suggestion, params: controller_params(id: test_ticket.display_id)[:params]
      assert_response 403
    end

    it 'should suggest tsf attributes based on workspace privileges in case freddy copolit exception is disabled' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
      hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
      add_agent_to_workspace(@agent, {privilege_list: %w[edit_ticket_properties ticket_field_suggester manage_tickets], workspace_display_id: hr_ws.display_id})
      allow(controller).to receive(:api_current_user).and_return(@agent)
      test_ticket = create_ticket({ workspace_id: hr_ws.display_id })
      @account.clear_workspaces_from_cache
      test_ticket.show_ml_tfs = true
      predicted_fields = {'group_id' => '2'}
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save
      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      expect(response.body).to match_json_expression(test_ticket.ml_tfs_attributes)
    end

    it 'should list recent tickets with no recent ticket' do
      Helpdesk::Ticket.delete_all
      test_ticket = create_ticket
      get :recent_tickets, controller_params(id: test_ticket.display_id)
      assert_response 200
      resp = JSON.parse(@response.body)
      expect(resp.size).to be(0)
    end

    it 'should list recent tickets' do
      Helpdesk::Ticket.delete_all
      requester = add_new_user(@account)
      test_ticket1 = create_ticket({requester_id: requester.id})
      test_ticket2 = create_ticket({requester_id: requester.id})
      get :recent_tickets, controller_params(id: test_ticket2.display_id)
      assert_response 200
      resp = JSON.parse(@response.body)
      recent_ticket = resp.first
      expect(recent_ticket['subject']).to eql(test_ticket1.subject)
    end

    it 'should fetch agent group dropdown values with valid assign type' do
      stub_private_api
      get :fetch_drop_down_values, construct_params({ assign: 'agent_group', version: 'private'})
      assert_response 200
    ensure
      stub_public_api
    end

    it 'should not fetch agent group dropdown values with invalid assign type' do
      stub_private_api
      get :fetch_drop_down_values, construct_params({ assign: 'invalid_type', version: 'private'})
      response_data = JSON.parse(response.body)
      assert_equal response_data['success'], false
      assert_equal response_data['failed_flash'][0], 'Assign not_included'
    ensure
      stub_public_api
    end

    it 'should fetch agent group dropdown values with agents from group' do
      stub_private_api
      create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [1, 2, 3])
      group = Group.last
      agent_id = group.agents.first.id
      get :fetch_drop_down_values, controller_params({ assign: 'group', value: group.id })
      response_data = JSON.parse(response.body)
      assert_response 200
      response_data.flatten.include?(agent_id)
    ensure
      stub_public_api
    end

    it 'should fetch agent group dropdown values with groups as none' do
      stub_private_api
      get :fetch_drop_down_values, controller_params({ assign: 'group', version: 'private'})
      response_data = JSON.parse(response.body)
      assert_nil response_data
    ensure
      stub_public_api
    end

    it 'should fetch priority dropdown values with cutom chocice names' do
      stub_private_api
      changed_agent_choice = Faker::Name.name
      ticket_fields = Account.current.ticket_fields.find_by(name: 'priority')
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      ticket_fields.field_options = {}
      ticket_fields.field_options[:agent_choices] = [{ option_id: 1, value: changed_agent_choice }]
      ticket_fields.save
      key = MemcacheKeys.key(:ticket_fields, Account.current.id)
      MemcacheKeys.delete_from_cache(key)
      @account.clear_ticket_fields_from_cache
      get :fetch_drop_down_values, controller_params({ assign: 'priority', version: 'private'})
      assert_response 200
      # response_data = JSON.parse(response.body)
      # assert_equal changed_agent_choice, response_data.detect { |i| i['id'] == 1 }['name']
    ensure
      stub_public_api
    end

    it 'should show ticket mappings when ticket has predecessor and successor' do
      ticket_one = create_ticket
      ticket_two = create_ticket
      ticket_three = create_ticket
      allow_any_instance_of(Account).to receive(:agent_ticket_sharing?).and_return(true)
      controller.instance_variable_set('@private_ember_show_api', true)
      allow(controller).to receive(:shared_ticket?).and_return(true)
      expect(controller).not_to receive(:verify_object_state)
      TicketMappings.create(predecessor_ticket_id: ticket_one.id, successor_ticket_id: ticket_two.id, account_id: @account.id)
      TicketMappings.create(predecessor_ticket_id: ticket_two.id, successor_ticket_id: ticket_three.id, account_id: @account.id)
      get :mappings, controller_params({id: ticket_two.display_id })
      response_data = parse_response(response.body)
      assert_equal response_data['predecessor_ticket']['id'], ticket_one.display_id
      assert_equal response_data['successor_tickets'].first['id'], ticket_three.display_id
    end

    it 'should show ticket mapping when has archived predecessor & successor' do
      ticket_one = create_ticket(status: 5)
      ticket_two = create_ticket(status: 5)
      ticket_three = create_ticket(status: 5)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      # mock the lego record
      archive_core = Archive::Core::Ticket.new
      association_data = archive_core.create_archive_entity_body(ticket_one)
      lego_record = archive_core.add_lego_record(ticket_one, association_data)
      allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
      stub_archived_lego_record(ticket_one.id)
      stub_archived_lego_record(ticket_two.id)
      stub_archived_lego_record(ticket_three.id)
      TicketMappings.create(predecessor_ticket_id: ticket_one.id, successor_ticket_id: ticket_two.id, account_id: @account.id)
      TicketMappings.create(predecessor_ticket_id: ticket_two.id, successor_ticket_id: ticket_three.id, account_id: @account.id)
      get :mappings, params: controller_params({ id: ticket_two.display_id, successor_type: 'archived' })[:params]
      response_data = parse_response(response.body)
      assert_equal response_data['predecessor_ticket']['id'], ticket_one.display_id
      assert_equal response_data['successor_tickets'].first['id'], ticket_three.display_id
    end

    it 'should show ticket mappings when ticket has only successor and no predecessor' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      TicketMappings.create(predecessor_ticket_id: ticket1.id, successor_ticket_id: ticket2.id, account_id: @account.id)
      get :mappings, controller_params({id: ticket1.display_id })
      expect(response.status).to eq(200)
      response_data = parse_response(response.body)
      assert_nil response_data['predecessor_ticket']
      assert_equal response_data['successor_tickets'].first['id'], ticket2.display_id
    end

    it 'should show ticket mappings when predecessor and successor is not present' do
      ticket = create_ticket
      get :mappings, controller_params({id: ticket.display_id })
      response_data = parse_response(response.body)
      expect(response_data['predecessor_ticket']).to be_nil
      expect(response_data['successor_tickets']).to be_nil
    end

    # it 'should show ticket mappings - workspace' do
    #   workspace_setup
    #   add_agent_to_workspace(@agent, {privilege_list: ['manage_tickets']})
    #   mapping_tickets = ticket_mapping_setup
    #   get :mappings, controller_params({id: mapping_tickets.second.display_id })
    #   assert_response 200
    #   response_data = parse_response(response.body)
    #   assert_equal response_data['predecessor_ticket']['workspace_id'], mapping_tickets.first.workspace_id
    #   assert_equal response_data['successor_tickets'].first['workspace_id'], mapping_tickets.last.workspace_id
    # ensure
    #
    # end

    # it 'should show ticket mappings - workspace single mode' do
    #   allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(false)
    #   workspace_setup
    #   mapping_tickets = ticket_mapping_setup
    #   get :mappings, controller_params({id: mapping_tickets.second.display_id })
    #   assert_response 200
    #   response_data = parse_response(response.body)
    #   assert response_data['predecessor_ticket'].key?('workspace_id')
    #   assert response_data['successor_tickets'].first.key?('workspace_id')
    # ensure
    #   allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(false)
    #
    # end
  end

  describe '#List and associate problems' do

    before(:each) do
      stub_private_api
    end

    it 'should list problems' do
      Itil::Problem.delete_all
      test_problem = create_problem
      test_ticket = create_ticket
      get :list_problems, controller_params(id: test_ticket.display_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(@response.body)
      expect(resp['problems'].first['id']).to eql(test_problem.id)
    end

    it 'should not list problem for invalid ticket id' do
      Itil::Problem.delete_all
      get :list_problems, controller_params(id: 'x')
      expect(response).to have_http_status(404)
    end

    it 'should list associated problem' do
      test_problem = create_problem
      test_ticket = create_ticket
      link_problem(test_ticket, test_problem)
      get :associated_problem, controller_params(id: test_ticket.display_id)
      resp = JSON.parse(@response.body)
      expect(resp['problem']['id']).to eql(test_problem.id)
    end

    it 'should list associated problem without linking problem' do
      test_ticket = create_ticket
      get :associated_problem, controller_params(id: test_ticket.display_id)
      expect(response).to have_http_status(204)
      resp = JSON.parse(@response.body)
      expect(resp).to be_nil
    end

    it 'should throw access denied error if user does not have ticket permission' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      test_ticket = create_ticket
      get :associated_problem, params: controller_params(id: test_ticket.display_id)[:params]
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
      expect(response).to have_http_status(403)
    end
  end

  describe '#impacted services' do

    it 'should show impacted services for alert incidents' do
      @account.features.service_awareness.create
      serv1 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
      serv2 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
      ticket.cmdb_requests.create(item_id: serv1.id)
      ticket.cmdb_impacted_services.create(item_id: serv2.id)
      get :impacted_services, controller_params(id: ticket.display_id)
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to be(1)
    ensure
      @account.features.service_awareness.destroy
    end

    # it 'should show impacted services for alert incidents with workspace id' do
    #   enable_esm
    #   @account.features.service_awareness.create
    #   serv1 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
    #   serv2 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
    #   ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
    #   ticket.cmdb_requests.create(item_id: serv1.id)
    #   ticket.cmdb_impacted_services.create(item_id: serv2.id)
    #   get :impacted_services, controller_params(id: ticket.display_id)
    #   assert_response 200
    #   response = JSON.parse(@response.body)
    #   expect(response["associated_impacted_services"].size).to be(1)
    #   expect(response['associated_impacted_services']['service']['workspace_id']).to eql(serv2.workspace_id)
    # ensure
    #   @account.features.service_awareness.destroy
    #   Workspace.reset_current
    #
    # end

    it 'should show impacted services for alert incidents is nil' do
      @account.features.service_awareness.create
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
      get :impacted_services, controller_params(id: ticket.display_id)
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to be(0)
    ensure
      @account.features.service_awareness.destroy
    end

    it 'should show impacted services for major incidents' do
      stub_private_api
      @account.features.service_awareness.create
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket
      ticket.ticket_type = TicketConstants::MAJOR_INCIDENT
      ticket.save(validate: false)
      impacted_service = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket.cmdb_impacted_services.create(item_id: impacted_service.id)
      get :impacted_services, controller_params(id: ticket.display_id)
      assert_response 200
    ensure
      @account.features.service_awareness.destroy
      @account.features.major_incident&.destroy
    end

    it 'should add impacted services without feature' do
      @account.features.service_awareness.destroy
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      serv = create_config_item(ci_type_id: @account.ci_types.services.id)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: [serv.display_id] })
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to eq(1)
    end

    it 'should add impacted services for alert incident' do
      services = []
      2.times do
        services << create_config_item(ci_type_id: @account.ci_types.services.id)
      end
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: services.map(&:display_id) })
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to eq(2)
    end

    it 'should add impacted services for non alert incident' do
      services = []
      2.times do
        services << create_config_item(ci_type_id: @account.ci_types.services.id)
      end
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: services.map(&:display_id) })
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to eq(2)
    end

    it 'should not add impacted services for invalid ids' do
      serv1 = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: [serv1.display_id, @account.config_items.map(&:display_id).max + 1] })
      assert_response 400
      response_data = JSON.parse(@response.body)
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('item_ids', 'invalid_item_ids', code: :invalid_value)])
    end

    it 'should add impacted services to include existing associated services in response' do
      serv1 = create_config_item(ci_type_id: @account.ci_types.services.id)
      serv2 = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      ticket.cmdb_impacted_services.create(item_id: serv1.id)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: [serv2.display_id] })
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_impacted_services'].size).to eq(2)
    end

    it 'should not add impacted services with non array item ids' do
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: '' })
      response_data = JSON.parse(@response.body)
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('item_ids', :datatype_mismatch, expected_data_type: 'Array', prepend_msg: :input_received, given_data_type: String, code: :datatype_mismatch)])
    end

    it 'should not add impacted services for empty item ids' do
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      put :associate_impacted_services, construct_params({ id: ticket.display_id }, { item_ids: [] })
      response_data = JSON.parse(@response.body)
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('item_ids', 'invalid_item_ids', code: :invalid_value)])
    end

    context 'support in public api' do
      before do
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        config_item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
        Cmdb::ConfigItem.import([config_item])
        config_item = build_config_item({ci_type_id: @account.ci_types.hardware.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware], requester_id: @agent.id,  id: start_id + 2, display_id: start_display_id + 2}).attributes
        Cmdb::ConfigItem.import([config_item])
        @serv1 = @account.config_items.find(start_id + 1)
        @hard1 = @account.config_items.find(start_id + 2)
      end

      context '#create cases:' do
        it 'should not create ticket with impacted services for invalid ticket type' do
          params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', impacted_services: [{display_id: @serv1.display_id}])
          params[:type] = 'Service Request'
          post :create, construct_params({}, params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should create a ticket even if associated ci is nil' do
          params = ticket_params_hash.merge({ associate_ci: nil })
          post :create, construct_params({}, params)
          result = JSON.parse(response.body)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['ticket']['assets']).to be_nil
        end

        it 'should create ticket with impacted services' do
          params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', impacted_services: [{display_id: @serv1.display_id}])
          params[:type] = 'Incident'
          before_count = @account.tickets.count
          post :create, construct_params({}, params)
          expect(@account.tickets.reload.count).to eql(before_count + 1)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response = JSON.parse(@response.body)
          impacted_service = @account.tickets.last.config_service_items.first
          expect(impacted_service.display_id).to be(@serv1.display_id)
          expect(response['ticket']['impacted_services']).to be_present
        end

        it 'should create ticket with impacted services and assets' do
          params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', impacted_services: [{display_id: @serv1.display_id}], assets: [{display_id: @hard1.display_id}])
          params[:type] = 'Incident'
          before_count = @account.tickets.count
          post :create, construct_params({}, params)
          expect(@account.tickets.count).to eql(before_count + 1)
          expect(response).to have_http_status(:created)
          impacted_service = @account.tickets.last.config_service_items.first
          expect(impacted_service.display_id).to be(@serv1.display_id)
          expect(@account.tickets.last.config_items.first.display_id).to be(@hard1.display_id)
        end

        it 'should not create ticket with impacted services without service awareness' do
          @account.features.service_awareness.destroy!
          params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', impacted_services: [{display_id: @serv1.display_id}])
          params[:type] = 'Incident'
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          @account.features.service_awareness.create
        end

        it 'should not create ticket with impacted services with wrong format' do
          params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', impacted_services: [{id:  @serv1.display_id}])
          params[:type] = 'Incident'
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          expect(response_body['errors'][0]['message']).to(eq('Display Id is mandatory in impacted services body'))
        end

        it 'should create ticket even workspace id is not present in params' do
          params = ticket_params_hash
          allow_any_instance_of(Account).to receive(:draft_workspace_list?).and_return(true)
          post :create, construct_params({}, params)
          expect(JSON.parse(response.body)['ticket'].present?).to be_truthy
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should create ticket if the current workspace context is in draft state' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:draft])
          add_agent_to_workspace(@agent, { privilege_list: %w[edit_ticket_properties ticket_field_suggester], workspace_display_id: hr_ws.display_id })
          @account.clear_workspaces_from_cache
          allow(User).to receive(:current).and_return(@agent)
          allow_any_instance_of(Account).to receive(:draft_workspace_list?).and_return(true)
          params = ticket_params_hash.merge({ workspace_id: hr_ws.display_id, type: 'Case' })
          post :create, construct_params({ workspace_id: hr_ws.display_id }, params)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['ticket'].present?).to be_truthy
        end

        it 'should allow to create ticket if the current workspace context is in draft state but manage ticket is added' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, { privilege_list: %w[manage_tickets], workspace_display_id: hr_ws.display_id })
          @account.clear_workspaces_from_cache
          allow(User).to receive(:current).and_return(@agent)
          allow_any_instance_of(Account).to receive(:draft_workspace_list?).and_return(true)
          params = ticket_params_hash.merge({ workspace_id: hr_ws.display_id, type: 'Case' })
          post :create, construct_params({ workspace_id: hr_ws.display_id }, params)
          expect(JSON.parse(response.body)['ticket'].present?).to be_truthy
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context '#update cases:' do
        it 'should not update ticket with impacted services for invalid ticket type' do
          sample_ticket = create_ticket(status: 2, type: 'Service Request')
          params = update_ticket_params_hash.merge(impacted_services: [{display_id: Faker::Number.number(digits: 8)}])
          put :update, construct_params({ id: sample_ticket.display_id }, params)
          expect(response).to have_http_status(:bad_request)
        end

        it 'should not update ticket with impacted services without service awareness' do
          @account.features.service_awareness.destroy!
          sample_ticket = create_ticket(status: 2)
          put :update, construct_params({ id: sample_ticket.display_id }, {impacted_services: [{display_id: Faker::Number.number(digits: 8)}]})
          expect(response).to have_http_status(:bad_request)
          @account.features.service_awareness.create
        end

        it 'should update ticket with impacted services' do
          sample_ticket = create_ticket(status: 2)
          put :update, construct_params({ id: sample_ticket.display_id }, {impacted_services: [{display_id: @serv1.display_id}]})
          expect(response).to have_http_status(:ok)
          response = JSON.parse(@response.body)
          impacted_service = @account.tickets.find(sample_ticket.id).config_service_items.first
          expect(impacted_service.display_id).to be(@serv1.display_id)
          expect(response['ticket']['impacted_services']).to be_present
        end

        it 'should not update ticket with impacted services with wrong format' do
          sample_ticket = create_ticket(status: 2)
          put :update, construct_params({ id: sample_ticket.display_id }, {impacted_services: [{id: @serv1.display_id}]})
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          expect(response_body['errors'][0]['message']).to(eq('Display Id is mandatory in impacted services body'))
        end

        it 'should update ticket with attachments' do
          allow(controller).to receive(:ember_or_native_mobile?).and_return(true)
          attachment = create_sample_attachment
          cloud_file_attachments = [{ url: 'test@sample.com', filename: 'test_attachment', application_id: 1, provider: 'freshbooks' }]
          ticket = create_ticket
          params = { cc_emails: ['test1@gmail.com'], shared_attachments: [attachment.id], cloud_attachments: cloud_file_attachments}
          expect(ticket.attachments.size).to eq(0)
          expect(ticket.cloud_files.size).to eq(0)
          put :update, params: construct_params({ id: ticket.display_id }, params)[:params]
          assert_response 200
          ticket.reload
          expect(ticket.attachments.size).to eq(1)
          expect(ticket.cloud_files.size).to eq(1)
        end

        it 'should exclude unmandate field error and allow ticket creation' do
          stub_private_api
          sample_ticket = create_ticket({ status: 2 })
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
          allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
          allow_any_instance_of(Ticket::TicketsController).to receive(:check_privilege).and_return(true)
          create_business_rule({ rule_data: { action_data: { action: [{ name: ['description_html'], property: 'unmandate' }] }, condition_data: { all: nil }}})
          create_business_rule({ rule_data: { action_data: { action: [{ name: ['department_id'], property: 'unmandate' }] }, condition_data: { all: nil }}})
          put :update, construct_params({ id: sample_ticket.display_id }, { description: nil, department_id: '1', cc_emails: ['unmandatecheck@gmail.com'], br_validation_excludes: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJvcHRpb25hbCI6IltcInJlYXNvbl9mb3JfdGlja2V0XzI2Mjg5OVwiLCBcInJlcXVlc3RlZF9zZXJ2aWNlXzI2Mjg5OVwiLCBcInJlcXVlc3RlZF9pdGVtXzI2Mjg5OVwiLCBcInNlbGVjdF9kZXBhcnRtZW50XzI2Mjg5OVwiLCBcImRlcGFydG1lbnRfaWRcIiwgXCJncm91cF9pZFwiLCBcInJlc3BvbmRlcl9pZFwiXSIsImRpc2FibGVkIjoiW10iLCJoaWRkZW4iOiJbXCJyZXNvbHV0aW9uXzI2Mjg5OVwiLCBcImNhdGVnb3J5XCJdIn0=' })
          assert_response 200
          expect(JSON.parse(response.body)['ticket']['cc_emails'][0]).to eq('unmandatecheck@gmail.com')
        end

        it 'should sanitize nested level field and update it' do
          stub_private_api
          sample_ticket = create_ticket({ status: 2 })
          create_custom_nested_field({ labels: %w(label1 label2 label3) })
          params = { custom_fields: { label1: 'Australia', label2: 'New South Wales', label3: 'Sydney' }, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'}
          put :update, params: construct_params({ id: sample_ticket.display_id }, params)[:params]
          assert_response 200
          resp = JSON.parse(response.body)
          expect(resp['ticket']['custom_fields']['label1']).to eq('Australia')
          expect(resp['ticket']['custom_fields']['label2']).to eq('New South Wales')
          expect(resp['ticket']['custom_fields']['label3']).to eq('Sydney')
          expect(resp['ticket']['category']).to eq('Hardware')
          expect(resp['ticket']['sub_category']).to eq('Computer')
          expect(resp['ticket']['item_category']).to eq('Mac')
        end

        it 'should sanitize nested field and nullify level2 & level3 fields' do
          stub_private_api
          sample_ticket = create_ticket({ status: 2 })
          create_custom_nested_field({ labels: %w(label1 label2 label3) })
          params = { custom_fields: { label1: 'Australia' }, category: 'Hardware' }
          put :update, params: construct_params({ id: sample_ticket.display_id }, params)[:params]
          assert_response 200
          resp = JSON.parse(response.body)
          expect(resp['ticket']['custom_fields']['label1']).to eq('Australia')
          expect(resp['ticket']['custom_fields']['label2']).to be_nil
          expect(resp['ticket']['custom_fields']['label3']).to be_nil
          expect(resp['ticket']['category']).to eq('Hardware')
          expect(resp['ticket']['sub_category']).to be_nil
          expect(resp['ticket']['item_category']).to be_nil
        end

        it 'should thrown error if value provided only for level2 & level3 fields' do
          stub_private_api
          sample_ticket = create_ticket({ status: 2 })
          create_custom_nested_field({ labels: %w(label1 label2 label3) })
          params = { custom_fields: { label2: 'New South Wales', label3: 'Sydney' }, sub_category: 'Computer', item_category: 'Mac'}
          put :update, params: construct_params({ id: sample_ticket.display_id }, params)[:params]
          assert_response 400
          resp = JSON.parse(response.body)
          expect(resp['errors'][0]['field']).to eq('category')
          expect(resp['errors'][1]['field']).to eq('label1')
        end

        it 'should thrown error if value provided only for level2 field' do
          stub_private_api
          sample_ticket = create_ticket({ status: 2 })
          create_custom_nested_field({ labels: %w(label1 label2 label3) })
          params = { custom_fields: { label2: 'New South Wales' }, sub_category: 'Computer' }
          put :update, params: construct_params({ id: sample_ticket.display_id }, params)[:params]
          assert_response 400
          resp = JSON.parse(response.body)
          expect(resp['errors'][0]['field']).to eq('category')
          expect(resp['errors'][1]['field']).to eq('label1')
        end
      end

      context '#show cases:' do
        it 'should include impacted services when sideloaded option impacted_services given' do
          sample_ticket = create_ticket(status: 2)
          sample_ticket.cmdb_impacted_services.create!(item_id: @serv1.id)
          get :show, controller_params({ id: sample_ticket.display_id, include: 'impacted_services'})
          response = JSON.parse(@response.body)
          expect(response['ticket']['impacted_services']).to be_present
          impacted_service = @account.tickets.find(sample_ticket.id).config_service_items.first
          expect(impacted_service.display_id).to be(@serv1.display_id)
        end
      end
    end
  end

  describe '#associate assets' do

    before(:each) do
      stub_private_api
    end

    it 'should not show associated asset for invalid id' do
     get :associated_assets, controller_params(id: 'a')
     assert_response 404
   end

    it 'should show associated asset' do
      test_ticket = fetch_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      # cmdb_requests
      config_item1 = @account.config_items.first
      config_item2 = @account.config_items.second
      test_ticket.update({ cmdb_requests_attributes: { 'item_ids' => [config_item1.display_id, config_item2.display_id] } })
      # application_requests
      app_item = @account.cmdb_applications.first
      test_ticket.application_requests.build({ item_id: "#{app_item.id}" }).save

      get :associated_assets, controller_params(id: test_ticket.display_id)
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_assets'].size).to be(3)
    end

    it 'should throw access denied if account does not have cmdb feature' do
      test_ticket = fetch_ticket
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      get :associated_assets, params: controller_params(id: test_ticket.display_id)[:params]
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
      expect(response.status).to eq(403)
    end

    it 'should show associated asset with blueprint' do
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item1 = @account.config_items.first
      test_ticket.update({ cmdb_requests_attributes: { 'item_ids' => [config_item1.display_id] } })
      get :associated_assets, controller_params(id: test_ticket.display_id)
      assert_response 200
      response = JSON.parse(@response.body)
      blueprint = Asset::RequestBlueprint.render_as_hash(test_ticket.cmdb_requests || [], { view: :associated_cis }) || []
      actual_response = {}
      actual_response[:associated_assets] = blueprint
      expect(actual_response.as_json).to eql(response.as_json)
    end

    it 'should show associated asset for archived ticket' do
      test_ticket = create_ticket
      config_item1 = @account.config_items.first
      test_ticket.update({ cmdb_requests_attributes: { 'item_ids' => [config_item1.display_id] } })
      setup_archived_ticket_mocking(test_ticket)
      get :associated_assets, controller_params(id: test_ticket.display_id)
      assert_response 200
      response = JSON.parse(@response.body)
      blueprint = Asset::RequestBlueprint.render_as_hash(test_ticket.cmdb_requests || [], { view: :associated_cis }) || []
      actual_response = {associated_assets: blueprint}
      expect(actual_response.as_json).to eql(response.as_json)
    end

    it 'should show associated asset with meta data for loaner SR' do
      service_request = get_ticket(create_service_request)
      service_request.requested_catalog_items.destroy_all
      create_config_item(ci_type_id: @account.ci_types.laptop.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
      catalog_item = @account.catalog_items.last
      catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      catalog_item.ci_type_id = @account.ci_types.laptop.id
      catalog_item.save!
      add_service_request(service_request.display_id, { item_id: catalog_item.id })
      service_request.reload
      requested_item = service_request.requested_catalog_items.first
      requested_item.from_date = Time.zone.now.tomorrow.beginning_of_day
      requested_item.to_date = Time.zone.now.tomorrow.beginning_of_day + 1.day
      requested_item.save!
      service_request.reload
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      put :associated_assets, construct_params({ id: service_request.display_id })
      assert_response 200
      response = JSON.parse(@response.body)

      assert_includes response, 'meta'
      expect(response['meta']['ci_type_id']).to eql(@account.ci_types.laptop.id)
      expect(response['meta']['ci_type_label']).to eql(@account.ci_types.laptop.label)
    end

    it 'should not associate assets for invalid id' do
      get :associate_assets, controller_params(id: 'a')
      assert_response 404
    end

    it 'should associate assets for incident' do
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item1 = @account.config_items.first
      config_item2 = @account.config_items.second
      put :associate_assets, construct_params({ id: test_ticket.display_id }, { 'item_ids' => [config_item1.display_id, config_item2.display_id] } )
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_assets'].size).to be(2)
    end

    it 'should throw access denied if item has loaner_service_request' do
      test_ticket = create_ticket
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      config_item1 = @account.config_items.first
      config_item2 = @account.config_items.second
      test_ticket.cmdb_requests.create(item_id: config_item1.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :associate_assets, construct_params({ id: test_ticket.display_id }, { 'item_ids' => [config_item1.display_id, config_item2.display_id] } )
      assert_response 403
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
    end

    it 'should not associate assets when agent doesnt have edit_ticket_properties' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: {"tickets_scope": '2'}})
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      config_item1 = @account.config_items.first
      config_item2 = @account.config_items.second
      put :associate_assets, construct_params({ id: test_ticket.display_id }, { 'item_ids' => [config_item1.display_id, config_item2.display_id] } )
      assert_response 403
    end

    it 'should associate assets when agent has edit_ticket_properties' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets 0 edit_ticket_properties), modules_scope: {"tickets_scope": '2'}})
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      config_item1 = @account.config_items.first
      config_item2 = @account.config_items.second
      put :associate_assets, construct_params({ id: test_ticket.display_id }, { 'item_ids' => [config_item1.display_id, config_item2.display_id] } )
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_assets'].size).to be(2)
    end

    it 'should associate assets for loaned SR' do
      service_request = get_ticket(create_service_request)
      service_request.requested_catalog_items.destroy_all
      catalog_item = @account.catalog_items.last
      catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      catalog_item.save!
      add_service_request(service_request.display_id, { item_id: catalog_item.id })
      service_request.reload
      requested_item = service_request.requested_catalog_items.first
      requested_item.from_date = Time.zone.now.tomorrow.beginning_of_day
      requested_item.to_date = Time.zone.now.tomorrow.beginning_of_day + 1.day
      requested_item.save!
      service_request.reload
      config_item = @account.config_items.active.last
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      put :associate_assets, construct_params({ id: service_request.display_id }, {'item_ids' => [config_item.display_id] })
      assert_response 200
      service_request&.destroy
    end

    it 'should not replace asset for invalid id' do
      put :replace_asset, construct_params({ id: 'a' }, { item_id: 10 })
      assert_response 404
    end

    it 'should replace asset' do
      service_request = create_ticket({ticket_type: 'Service Request'})
      category = create_service_category
      loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
      req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
      service_request.update({ cmdb_requests_attributes: { 'item_ids' => [req_item.id] } })
      service_request.reload
      config_item = @account.config_items.active.first
      req_item.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      config_item1 = @account.config_items.active.second
      config_item1.usage_type = 2
      config_item1.save!
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      put :replace_asset, construct_params({ id: service_request.display_id }, { 'item_id' => config_item1.display_id })
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['associated_assets'].size).to be(1)
    ensure
      service_request&.destroy
    end

    it 'should throw access denied for replace asset' do
      service_request = create_ticket({ticket_type: 'Service Request'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(false)
      config_item1 = @account.config_items.first
      put :replace_asset, construct_params({ id: service_request.display_id }, { 'item_id' => config_item1.display_id })
      assert_response 403
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
    end

    it 'should detach asset' do
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item = @account.config_items.active.first
      cmd_req = test_ticket.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :detach_asset, construct_params({ id: test_ticket.display_id }, { cmdb_req_id: cmd_req.id } )
      assert_response 204
    end

    it 'should detach asset for loaner SR' do
      service_request = get_ticket(create_service_request)
      service_request.cmdb_requests.destroy_all
      service_request.application_requests.destroy_all
      service_request.requested_catalog_items.destroy_all
      category = create_service_category
      loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
      req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
      service_request.reload
      config_item = @account.config_items.active.first
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      cmd_req = req_item.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :detach_asset, construct_params({ id: service_request.display_id }, { cmdb_req_id: cmd_req.id } )
      assert_response 204
    end

    it 'should not detach asset for invalid req params' do
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item = @account.config_items.active.first
      test_ticket.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :detach_asset, construct_params({ id: test_ticket.display_id }, { test: config_item.id } )
      response = JSON.parse(@response.body)
      assert_response 400
      expect(response['errors'].first['code']).to eql('invalid_field')
    end

    it 'should not detach asset for invalid asset req id' do
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item = @account.config_items.active.first
      test_ticket.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :detach_asset, construct_params({ id: test_ticket.display_id }, { cmdb_req_id: 'a' } )
      response = JSON.parse(@response.body)
      assert_response 400
      expect(response['errors'].first['message']).to eql('The value provided is of type String.It should be of type Integer')
    end

    it 'should not detach asset with unassociated ticket' do
      test_ticket = create_ticket
      test_ticket1 = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item = @account.config_items.active.first
      test_ticket.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      cmd_req1 = test_ticket1.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      put :detach_asset, construct_params({ id: test_ticket.display_id }, { cmdb_req_id: cmd_req1.id } )
      response = JSON.parse(@response.body)
      assert_response 400
      expect(response['errors'].first['message']).to eql('invalid_item_id')
    end

    it 'should not detach asset with asset type' do
      config_item = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket = create_ticket(ticket_params_hash)
      cmdb_req = ticket.cmdb_impacted_services.create(item_id: config_item.id)
      put :detach_asset, construct_params({ id: ticket.display_id }, { cmdb_req_id: cmdb_req.id, asset_type: Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER })
      assert_response 204
      expect(ticket.cmdb_impacted_services.find_by(id: cmdb_req.id)).to be_nil
    end

    it 'should detach asset with both assets and services attached' do
      config_item = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket = create_ticket(ticket_params_hash)
      cmdb_req1 = ticket.cmdb_impacted_services.create(item_id: config_item.id)
      cmdb_req2 = ticket.cmdb_requests.create(item_id: config_item.id)
      put :detach_asset, construct_params({ id: ticket.display_id }, { cmdb_req_id: cmdb_req1.id, asset_type: Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER })
      assert_response 204
      expect(ticket.cmdb_impacted_services.find_by(id: cmdb_req1.id)).to be_nil
      expect(ticket.cmdb_requests.find_by(id: cmdb_req2.id)).not_to be_nil
    end

    it 'should not detach asset with invalid asset type' do
      config_item = create_config_item(ci_type_id: @account.ci_types.services.id)
      ticket = create_ticket(ticket_params_hash)
      cmdb_req = ticket.cmdb_impacted_services.create(item_id: config_item.id)
      put :detach_asset, construct_params({ id: ticket.display_id }, { cmdb_req_id: cmdb_req.id, asset_type: 'invalid' })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['errors'][0]['message']).to eql("It should be one of these values: '#{Cmdb::AssetAssociationConstants::ASSOCIATION_TYPE.join(',')}'")
    end

    it 'should not allow business agent to detach asset' do
      test_business_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent'])
      test_ticket = create_ticket
      test_ticket.cmdb_requests.destroy_all
      test_ticket.application_requests.destroy_all
      config_item = @account.config_items.active.first
      cmd_req = test_ticket.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      login_as(test_business_agent)

      put :detach_asset, construct_params({ id: test_ticket.display_id }, { cmdb_req_id: cmd_req.id } )

      assert_response 403
    end

    it 'should public api v2 return assets' do
      service_request = create_ticket({ticket_type: 'Service Request'})
      category = create_service_category
      loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
      req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
      service_request.update({ cmdb_requests_attributes: { 'item_ids' => [req_item.id] } })
      service_request.reload
      config_item = @account.config_items.active.first
      req_item.cmdb_requests.create(item_id: config_item.id, from_date: 1.day.ago, to_date: 10.days.from_now)
      config_item1 = @account.config_items.active.second
      config_item1.usage_type = 2
      config_item1.save!
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      stub_public_api
      get :show, controller_params(id: service_request.display_id, include: 'assets')
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response.dig('ticket', 'assets').size).to be(1)
    ensure
      service_request&.destroy
    end

    it 'should show lookup field data in HR workspace for public api' do
      test_role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      primary_ws = Workspace.primary_workspace
      secondary_ws = create_workspaces(primary: false)
      ws_info = {
        workspace_info: [
          {workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles:[{role_id: test_role.id}]},
          {workspace_id: secondary_ws.display_id, observer_of: [], member_of: [], roles:[{role_id: test_role.id}]}
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')

      create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field', workspace_id: primary_ws.display_id })
      lookup_field_secondary = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field', workspace_id: secondary_ws.display_id })
      field_choices = Account.current.cmdb_locations.select(:id).first

      test_ticket = create_ticket(workspace_id: secondary_ws.display_id, responder_id: agent.id)
      test_ticket.additional_data.send("#{lookup_field_secondary.prefered_ff_col}=", field_choices.id)
      test_ticket.additional_data.save(validate: false)
      test_ticket.reload

      stub_public_api
      get :show, controller_params(id: test_ticket.display_id)
      response = JSON.parse(@response.body)
      expect(response['ticket']['custom_fields'][lookup_field_secondary.field_display_name]).to eq(field_choices.id)
    end

    context 'Associate CI cases in ITAM' do

      before_all do
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        User.first.make_current
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end

      it 'should replace CI using replace_asset endpoint' do
        old_device_id = Faker::Number.number(digits: 4)
        new_device_id = Faker::Number.number(digits: 4)
        config_items_response = { devices: [{name: 'test-device', device_id: new_device_id, usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s }], resources: [], assets: [], businessapps: [] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: config_items_response.to_json))
        service_request = create_ticket({ticket_type: 'Service Request'})
        category = create_service_category
        loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
        req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
        req_item.device42_cmdb_requests.create(item_id: old_device_id, from_date: 1.day.ago, to_date: 10.days.from_now)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
        put :replace_asset, construct_params({ id: service_request.display_id }, { 'item_id' => new_device_id })
        assert_response 200
        device42_cmdb_requests = req_item.reload.device42_cmdb_requests
        expect(device42_cmdb_requests.size).to eq(1)
        expect(device42_cmdb_requests.first.item_id).to eq(new_device_id)
      ensure
        service_request&.destroy
      end

      it 'should log errors when we receive errors from ITAM service' do
        service_request = create_ticket({ticket_type: 'Service Request'})
        category = create_service_category
        loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
        req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
        req_item.device42_cmdb_requests.create(item_id: Faker::Number.number(digits: 4), from_date: 1.day.ago, to_date: 10.days.from_now)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
        allow_any_instance_of(Itam::AuthGateway::Device42Core::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
        put :replace_asset, construct_params({ id: service_request.display_id }, { 'item_id' => 1 })
        assert_response(400)
        expect(parsed_response['errors'].first).to eq({'field' => 'item_ids', 'message' => 'invalid_item_ids', 'code' => 'invalid_value'})
      ensure
        service_request&.destroy
      end

      # Should block only associate_assets, associated_assets and detach_asset endpoints if itam_powered_from_device42 flag is enabled
      describe 'should block old asset association endpoints' do
        it 'should throw 404 for associate_assets' do
          config_item = create_config_item(ci_type_id: @account.ci_types.services.id)
          ticket = create_ticket(ticket_params_hash)
          cmdb_req = ticket.cmdb_requests.create(item_id: config_item.id)
          put :associate_assets, construct_params({ id: ticket.display_id }, { cmdb_req_id: cmdb_req.id })
          assert_response 404
        end

        it 'should throw 404 for associated_assets' do
          test_ticket = create_ticket
          config_item1 = @account.config_items.first
          test_ticket.update({ cmdb_requests_attributes: { 'item_ids' => [config_item1.display_id] } })
          get :associated_assets, controller_params(id: test_ticket.display_id)
          assert_response 404
        end

        it 'should throw 404 for detach_asset' do
          config_item = create_config_item(ci_type_id: @account.ci_types.services.id)
          ticket = create_ticket(ticket_params_hash)
          cmdb_req = ticket.cmdb_requests.create(item_id: config_item.id)
          put :detach_asset, construct_params({ id: ticket.display_id }, { cmdb_req_id: cmdb_req.id })
          assert_response 404
        end
      end
    end
  end

  describe '#ticket tabs' do

    before(:each) do
      stub_private_api
    end

    it 'should list tabls for growth plan' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      ticket = create_ticket
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      result = parse_response(@response.body).to_s
      assert_response 200
      # only show activities and tasks tabs
      result.should_not include('related_tickets')
      result.should_not include('assets')
      result.should_not include('associations')
      result.should include('activity')
      result.should include('tasks')
    ensure
      ticket&.destroy
    end

    it 'should list tabls for starter plan' do
      ticket = create_ticket
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      result = parse_response(@response.body).to_s
      assert_response 200
      assert_includes(result, 'related_tickets')
      assert_includes(result, 'assets')
      assert_includes(result, 'associations')
      assert_includes(result, 'activity')
      assert_includes(result, 'tasks')
    ensure
      ticket&.destroy
    end

    it 'should list tabls for incident' do
      ticket = create_ticket
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should list tabls for SR' do
      ticket = create_ticket({ticket_type: 'Service Request'})
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should show tabs for shared ticket' do
      ticket = get_ticket(create_service_request)
      allow_any_instance_of(Ticket::TicketsController).to receive(:only_shared_ticket_access?).and_return(true)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      @response.body.should include('requested_items')
    ensure
      ticket&.destroy
    end

    it 'should show tabs for minor ticket' do
      ticket = create_related_ticket({}, true)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should show tabs for major ticket' do
      ticket = create_related_ticket({}, false)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should show tabs for related ticket' do
      ticket = create_ticket
      ticket.update(spam: false)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should show tabs with approvals' do
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
      create_approval(ticket.id, @agent.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], 2)
      get :tabs, controller_params(id: ticket.display_id)
      assert_response 200
    ensure
      ticket&.destroy
    end

    it 'should show tabs with approvals when approvals_writes_to_service flag is enabled' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: true, response:  { count: 1 } ))
      get :tabs, controller_params(id: ticket.display_id)
      assert_response 200
    end

    it 'should show tabs with approvals for archived tickets when approvals_writes_to_service flag is enabled' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
      stub_archived_lego_record(ticket.id)
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: true, response:  { count: 1 } ))
      get :tabs, controller_params(id: ticket.display_id)
      assert_response 200
    end

    it 'should show tabs for associations' do
      ticket = create_ticket
      problem = create_problem
      link_problem(ticket, problem)
      @change = create_change
      link_change(ticket, @change)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      result = parse_response(@response.body)
      assert_equal result[3]['name'], 'associations'
      assert_equal result[3]['count'], 2
      assert_equal result[3]['associated_modules'], %w[problem change]
    ensure
      @change&.destroy
      problem&.destroy
      ticket&.destroy
    end

    it 'should show tabs when ticket has no associations' do
      ticket = create_ticket
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      result = parse_response(@response.body)
      assert_equal result[3]['count'], 0
    ensure
      ticket&.destroy
    end

    it 'should impacted services tab for alert ticket with flag' do
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      result = parse_response(@response.body)
      assert_includes result.to_s, 'impacted_services'
    ensure
      ticket&.destroy
    end

    it 'should impacted services tab for non alert ticket with flag' do
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      result = parse_response(@response.body)
      assert_includes result.to_s, 'impacted_services'
    ensure
      ticket&.destroy
    end

    it 'should impacted services tab for non SR with flag' do
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 200
      result = parse_response(@response.body)
      assert_equal result.to_s.include?('impacted_services'), false
    ensure
      ticket&.destroy
    end

    it 'should not show impacted services tab when cmdb feature is not present' do
      @account.features.cmdb.destroy
      ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
      get :tabs, construct_params({id: ticket.display_id, version: 'private'})
      expect(response).to have_http_status(:ok)
      result = parse_response(@response.body)
      expect(result.to_s.include?('impacted_services')).to be(false)
    ensure
      ticket&.destroy
      @account.features.cmdb.create
    end

    context 'ITAM powered from Device42 flag is enabled' do

      before_all do
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end

      let(:ticket) { create_ticket }

      it 'should not show inventory_and_services tab when cmdb feature is not present' do
        begin
          @account.features.cmdb.destroy
          Account.current.features.hardware_asset_management.destroy
          ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
          get :tabs, construct_params({id: ticket.display_id, version: 'private'})
          expect(response).to have_http_status(:ok)
          result = parse_response(@response.body)
          expect(result.to_s.include?('inventory_and_services')).to be(false)
        ensure
          @account.features.cmdb.create
          Account.current.features.hardware_asset_management.create
        end
      end

      it 'should show the inventory_and_services tab with count 0 when there are no associations available' do
        get :tabs, construct_params({id: ticket.display_id, version: 'private'})
        assert_response 200
        result = parse_response(@response.body)
        inventory_and_services_tab = result.find { |tab| tab['name'] == 'inventory_and_services' }
        expect(inventory_and_services_tab).not_to be_nil
        expect(inventory_and_services_tab['count']).to eq(0)
        expect(result.to_s).not_to include('assets')
      end

      it 'Should show the inventory_and_services tab and hide the impacted_services tab for the ticket' do
        ticket.cmdb_requests.create!(
          Itam::Cmdb::Request::ITEM_TYPE.values.map do |item_type|
            { item_id: Faker::Number.number(digits: 5), item_type: item_type }
          end
        )
        ticket.cmdb_requests.create!(item_id: Faker::Number.number(digits: 5), item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser])
        get :tabs, construct_params({id: ticket.display_id, version: 'private'})
        assert_response 200
        result = parse_response(@response.body)
        impacted_services_tab = result.find { |tab| tab['name'] == 'impacted_services' }
        expect(impacted_services_tab).to be_nil
        inventory_and_services_tab = result.find { |tab| tab['name'] == 'inventory_and_services' }
        expect(inventory_and_services_tab).not_to be_nil
        expect(inventory_and_services_tab['count']).to eq(ticket.cmdb_requests.size)
        expect(result.to_s).not_to include('assets')
      end

      it 'Should show the inventory_and_services tab and count for the loaner service requests' do
        loaner_sr = get_ticket(create_service_request)
        loaner_sr.requested_catalog_items.first.cmdb_requests.create!(item_id: Faker::Number.number(digits: 5), item_type: Itam::Cmdb::Request::ITEM_TYPE.values.sample)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
        get :tabs, construct_params({id: loaner_sr.display_id, version: 'private'})
        assert_response 200
        result = parse_response(@response.body)
        inventory_and_services_tab = result.find { |tab| tab['name'] == 'inventory_and_services' }
        expect(inventory_and_services_tab).not_to be_nil
        expect(inventory_and_services_tab['count']).to eq(loaner_sr.requested_catalog_items.first.cmdb_requests.size)
        expect(result.to_s).not_to include('assets')
      end

      it 'Should show the inventory_and_services tab and count for the archived tickets' do
        archived_ticket = create_ticket
        archived_ticket.cmdb_requests.create!(item_id: Faker::Number.number(digits: 5), item_type: Itam::Cmdb::Request::ITEM_TYPE.values.sample)
        setup_archived_ticket_mocking(archived_ticket)
        archived_ticket = @account.archived_tickets.find_by(display_id: archived_ticket.display_id)
        get :tabs, construct_params({id: archived_ticket.display_id, version: 'private'})
        assert_response 200
        result = parse_response(@response.body)
        inventory_and_services_tab = result.find { |tab| tab['name'] == 'inventory_and_services' }
        expect(inventory_and_services_tab).not_to be_nil
        expect(inventory_and_services_tab['count']).to eq(archived_ticket.cmdb_requests.size)
        expect(result.to_s).not_to include('assets')
      end
    end
  end

  describe 'Ticket tabs - Approvals Microservice cases' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :ApprovalsCountByScope
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      log_in(@agent)
    end

    it 'should show tabs with approvals' do
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
      get :tabs, controller_params(id: ticket.display_id)
      assert_response 200
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.detect { |x| x['name'] == 'approvals' }['count']).to eq(1)
    end

    it 'should show tabs with approvals even when there is any error in microservice' do
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
      error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
      GrpcMock.stub_request(rpc_endpoint).to_raise(error)
      get :tabs, controller_params(id: ticket.display_id)
      assert_response 200
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.detect { |x| x['name'] == 'approvals' }['count']).to eq(0)
    end

    context 'when itsm_approvals_cancellation enabled' do
      def rpc_name
        :CancelRequestedApprovals
      end

      it 'should cancel the approval when ticket is closed' do
        allow_any_instance_of(Account).to receive(:itsm_cancel_approvals?).and_return(true)
        mocked_response_hash = multi_status_response(response: true)
        ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        ticket.status = 5
        ticket.save
      end

      it 'should cancel the approval when ticket type changed' do
        allow_any_instance_of(Account).to receive(:itsm_cancel_approvals?).and_return(true)
        mocked_response_hash = multi_status_response(response: true)
        ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.save
      end

      it 'should not cancel the approval when ticket type changed if ticket_bulk_closure is true' do
        RequestStore.store[:ticket_bulk_closure] = true
        allow_any_instance_of(Account).to receive(:itsm_cancel_approvals?).and_return(true)
        mocked_response_hash = multi_status_response(response: true)
        ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, responder_id: @agent.id)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.save
      end
    end
  end

  describe '#Ticket latest note' do

    before(:each) do
      stub_private_api
    end

    it 'should list latest note if reply is present' do
      test_ticket = create_ticket
      create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 0)
      get :latest_note, construct_params(id: test_ticket.display_id)
      expect(response.body).to match_json_expression(latest_note_pattern(test_ticket))
    end

    it 'should list latest note with HTML tags removed' do
      test_ticket = create_ticket
      create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 0, body: 'Testing &nbsp; notes')
      get :latest_note, construct_params(id: test_ticket.display_id)
      response_hash = parse_response(response.body)
      expect(response_hash['conversation']['body_text'].to_s).to eq('Testing   notes')
    end

    it 'should list latest note if public note is present' do
      test_ticket = create_ticket
      create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2)
      get :latest_note, construct_params(id: test_ticket.display_id)
      expect(response.body).to match_json_expression(latest_note_pattern(test_ticket))
    end

    it 'should list latest note if private note is present' do
      test_ticket = create_ticket
      create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2, private: 0)
      get :latest_note, construct_params(id: test_ticket.display_id)
      expect(response.body).to match_json_expression(latest_note_pattern(test_ticket))
    end

    it 'should list latest note if forward note is present' do
      test_ticket = create_ticket
      create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 6)
      get :latest_note, construct_params(id: test_ticket.display_id)
      expect(response.body).to match_json_expression(latest_note_pattern(test_ticket))
    end

    it 'should list latest note if note is present with forgotten user' do
      test_ticket = create_ticket
      test_agent = add_new_user(@account)
      create_note(user_id: test_agent.id, ticket_id: test_ticket.id, source: 0)
      forget_user(test_agent)
      get :latest_note, construct_params(id: test_ticket.display_id)
      expect(response.body).to match_json_expression(latest_note_pattern(test_ticket))
    end

    it 'should list latest note if notes are not present' do
      test_ticket = create_ticket
      get :latest_note, construct_params(id: test_ticket.display_id)
      response_hash = parse_response(response.body)
      assert_response 200
      assert_equal test_ticket.display_id, response_hash['ticket']['id']
      assert_equal test_ticket.description, response_hash['ticket']['description_text']
    end

    it 'should display ticket description with HTML if notes are not present' do
      test_ticket = create_ticket(description: 'Testing &nbsp; description')
      get :latest_note, construct_params(id: test_ticket.display_id)
      response_hash = parse_response(response.body)
      expect(response_hash['ticket']['description_text'].to_s).to eq('Testing   description')
    end
  end

  describe '#CSAT Response' do

    it 'should show csat response for ticket' do
      ticket = create_ticket
      submit_ticket_survey(ticket)
      get :csat_response, construct_params({id: ticket.display_id})
      assert_response 200
    end

    it 'should show csat4 response for ticket' do
      ticket = create_ticket
      @survey = create_migrated_survey({user_id: User.first.id})
      submit_ticket_survey(ticket)
      survey_result = ticket.survey_results.first
      choice_question = @survey.survey_questions.first
      text_question = @survey.survey_questions.last
      survey_result.response_data = { choice_question&.id.to_s => choice_question.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }
      survey_result.save
      get :csat_response, construct_params({id: ticket.display_id})
      assert_response 200
    ensure
    end

    it 'should show csat4 response for ticket without response data' do
      ticket = create_ticket
      submit_ticket_survey(ticket)
      survey_result = ticket.survey_results.first
      survey_result.response_data = nil
      survey_result.save
      survey_result.survey.config[:options] = [{}, {}]
      update_survey_config(survey_result.survey)
      get :csat_response, construct_params({id: ticket.display_id})
      assert_response 200
    end

    it 'should show csat response for ticket without survey result' do
      ticket = create_ticket
      get :csat_response, construct_params({id: ticket.display_id})
      assert_response 204
    ensure
      ticket&.destroy
    end

    it 'should show response data view for ticket' do
      stub_private_api
      ticket = create_ticket
      submit_ticket_survey(ticket)
      get :csat_response, construct_params({id: ticket.display_id})
      assert_response 200
      expect(JSON.parse(response.body).key?('id')).to be_falsey
    end
  end

  describe '#Ticket acknowledge' do

    it 'should not acknowledge ticket without oncall feature' do
      @account.features.oncall_scheduling.destroy
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id] })
      ticket = create_ticket({}, group)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 403
      match_json(request_error_pattern(:require_feature, feature: 'Oncall Scheduling'))
    end

    it 'should acknowledge ticket' do
      @account.features.oncall_scheduling.create
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_list: [@agent.id] })
      ticket = create_ticket({}, group)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 200
      response = parse_response @response.body
      expect(response['ticket']['acknowledged_at']).not_to be_nil
      assert_equal @agent.id, response['ticket']['acknowledged_by_id']
      assert_equal @agent.id, ticket.reload.responder_id # agent assigned via callback
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge ticket without group' do
      @account.features.oncall_scheduling.create
      ticket = create_ticket()
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('acknowledged_by_id', 'On call actions are not available for this ticket')])
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge ticket without oncall_group' do
      @account.features.oncall_scheduling.create
      group = create_group_with_agents(@account, { agent_ids: [@agent.id] })
      ticket = create_ticket({}, group)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('acknowledged_by_id', 'On call actions are not available for this ticket')])
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge SR' do
      @account.features.oncall_scheduling.create
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id, test_agent.id] })
      ticket = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST }, group)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('acknowledged_by_id', 'On call actions are not available for this ticket')])
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge for already acknowledged and agent assigned ticket' do
      @account.features.oncall_scheduling.create
      group = create_group_with_agents(@account, { ocs_schedule_id: 1 })
      first_test_agent = add_agent_to_account(@account, {first_name: 'testing3', last_name: 'lname',
                                      email: Faker::Internet.email,
                                      active: 1, role: 4,
                                      group_id: group.id})
      ticket = create_ticket({}, group)
      ticket.acknowledged_by_id = first_test_agent.user.id
      ticket.save!
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['code']).to eql('already_acknowledged_and_assigned')
      expect(response_data['message']).to eql('This ticket is already acknowledged and assigned to an agent')
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge for closed/resolved ticket' do
      @account.features.oncall_scheduling.create
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id, test_agent.id] })
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample }, group)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('acknowledged_by_id', 'Cannot acknowledge closed/resolved ticket')])
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge for spam ticket' do
      @account.features.oncall_scheduling.create
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id, test_agent.id] })
      ticket = create_ticket({}, group)
      ticket.update(spam: true)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge for deleted ticket' do
      @account.features.oncall_scheduling.create
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id, test_agent.id] })
      ticket = create_ticket({}, group)
      ticket.update(deleted: true)
      put :acknowledge, controller_params({id: ticket.display_id })
      assert_response 400
    ensure
      @account.features.oncall_scheduling.destroy
    end

    it 'should not acknowledge for ticket after group deletion' do
      @account.features.oncall_scheduling.create
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id, test_agent.id] })
      ticket = create_ticket({}, group)
      group.delete
      test_agent.make_current
      put :acknowledge, controller_params({id: ticket.display_id })
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('acknowledged_by_id', 'On call actions are not available for this ticket')])
      assert_equal ticket.reload.responder_id, nil # agent will not be assigned
      assert_response 400
    ensure
      @account.features.oncall_scheduling.destroy
      User.reset_current
    end
  end

  describe '#Execute scenario' do

    before(:each) do
      stub_private_api
    end

    it 'should not execute scenario when id is wrong' do
      ticket1 = create_ticket
      params = { ids: [ticket1.display_id], scenario_id: 1212  }
      put :execute_scenario, construct_params(params, params)
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_scenario_id', :invalid_id, id: 1212)])
    end

    it 'should not execute scenario when ticket ids is wrong' do
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
      params = { ids: [12112121], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_ticket_ids', :invalid_list, { list: '12112121' })])
    end

    it 'should not execute scenario when scenario id is not present' do
      ticket1 = create_ticket
      params = { ids: [ticket1.display_id]  }
      put :execute_scenario, construct_params(params, params)
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('scenario_id', 'It should be of type Positive Integer', { code: 'missing_field' })])
    end

    it 'should not execute scenario when scenario id is not positive integer' do
      ticket1 = create_ticket
      params = { ids: [ticket1.display_id], scenario_id: -100  }
      put :execute_scenario, construct_params(params, params)
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
    end

    it 'should not execute scenario when agent doesnt have access to the scenario' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 merge_or_split_ticket), modules_scope: {"tickets_scope": '2'}})
      temp_agent = add_agent(@account, active: 1, role_ids: [role.id])
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: temp_agent.id} ))
      ticket1 = create_ticket
      params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      assert_response 403
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('access_denied', :access_denied, { code: 'access_denied' })])
    end

    it 'should execute scenario on given ticket ids' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
      params = { ids: [ticket1.display_id, ticket2.display_id, ticket3.display_id], scenario_id: scn_automation.id }
      Sidekiq::Testing.inline! do
        put :execute_scenario, construct_params(params, params)
      end
      response_hash = parse_response(response.body)
      assert_response 202
      assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['ids']
      assert_equal TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], ticket1.reload.priority
      assert_equal TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], ticket2.reload.priority
      assert_equal TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], ticket3.reload.priority
    end

    it 'should execute scenario on single ticket' do
      ticket1 = create_ticket
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
      params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      assert_response 204
      assert_equal TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], ticket1.reload.priority
    end

    it 'should raise scenario delegator errors' do
      ticket1 = create_ticket
      params = { ids: [ticket1.display_id, Faker::Number.number(digits: 5)], scenario_id: 1 }
      put :execute_scenario, params: construct_params(params, params)[:params]
      expect(response.status).to eq(400)
      resp = JSON.parse(response.body)
      expect(resp['errors'][0]['field']).to eq('invalid_scenario_id')
      expect(resp['errors'][1]['field']).to eq('invalid_ticket_ids')
    end

    it 'should not execute scenario on single ticket due to item save failure' do
      ticket = create_ticket
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'priority', value: '100'}]} ))
      params = { ids: [ticket.display_id], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('priority', 'should be a valid priority')])
    end

    it 'should not execute scenario on single ticket due to business rule on priority' do
      ticket1 = create_ticket
      create_business_rule( rule_data: {"action_data": {"action": [{"name": ['priority'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
      params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      response_hash = parse_response(response.body)
      assert_response 400
      response_hash = response_hash['errors'][0]
      assert_equal 'Business Rules Violated', response_hash['message']
      assert_equal 'priority', response_hash['description']['field_is_disabled']
      assert_equal 'violated_business_rules', response_hash['code']
    ensure
      destroy_business_rule
    end

    it 'should not execute scenario on single ticket due to business rule on status' do
      ticket1 = create_ticket
      create_business_rule( rule_data: {"action_data": {"action": [{"name": ['status'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'status', value: '3'}]} ))
      params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
      put :execute_scenario, construct_params(params, params)
      response_hash = parse_response(response.body)
      assert_response 400
      response_hash = response_hash['errors'][0]
      assert_equal 'Business Rules Violated', response_hash['message']
      assert_equal 'status', response_hash['description']['field_is_disabled']
      assert_equal 'violated_business_rules', response_hash['code']
    ensure
      destroy_business_rule
    end

    it 'should not execute scenario on multiple ticket due to business rule on priority' do
      Sidekiq::Worker.clear_all
      create_business_rule( rule_data: {"action_data": {"action": [{"name": ['priority'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      ticket_priority = ticket1.priority
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
      params = { ids: [ticket1.display_id, ticket2.display_id, ticket3.display_id], scenario_id: scn_automation.id }
      Sidekiq::Testing.inline! do
        put :execute_scenario, construct_params(params, params)
      end
      response_hash = parse_response(response.body)
      assert_response 202
      assert_equal Sidekiq::Queues.jobs_by_queue['realtime_high'].size, 0
      assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['ids']
      assert_equal ticket_priority, ticket1.reload.priority
      assert_equal ticket_priority, ticket2.reload.priority
      assert_equal ticket_priority, ticket3.reload.priority
    ensure
      destroy_business_rule
    end

    it 'should not execute scenario on multiple ticket due to business rule on status' do
      Sidekiq::Worker.clear_all
      create_business_rule( rule_data: {"action_data": {"action": [{"name": ['status'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      ticket_status = ticket1.status
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'status', value: '3'}]} ))
      params = { ids: [ticket1.display_id, ticket2.display_id, ticket3.display_id], scenario_id: scn_automation.id }
      Sidekiq::Testing.inline! do
        put :execute_scenario, construct_params(params, params)
      end
      response_hash = parse_response(response.body)
      assert_response 202
      assert_equal Sidekiq::Queues.jobs_by_queue['realtime_high'].size, 0
      assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['ids']
      assert_equal ticket_status, ticket1.reload.status
      assert_equal ticket_status, ticket2.reload.status
      assert_equal ticket_status, ticket3.reload.status
    ensure
      destroy_business_rule
    end
  end

  describe '#Spam and unspam' do
    before(:each) do
      stub_private_api
    end

    it 'should spam tickets' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(spam: false)
        ticket_display_ids << tic.display_id
      end
      post :spam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
      assert_response 200
    end

    it 'should not spam tickets for invalid params' do
      put :spam_multiple, construct_params({ids: ['1']})
      result = JSON.parse(response.body)
      expect(result['errors'][0]['message']).to eql('It should be of type Positive Integer')
    end

    it 'should not spam mulitple for unauthorized agent' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(spam: false)
        ticket_display_ids << tic.display_id
      end
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      post :spam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == ticket_display_ids
      assert result['errors'][0]['code'] == 'access_denied'
    end

    it 'should not unspam mulitple for unauthorized agent' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(spam: false)
        ticket_display_ids << tic.display_id
      end
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: group_role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == ticket_display_ids
    end

    it 'should not unspam mulitple for invalid params' do
      put :unspam_multiple, construct_params({ids: ['1']})
      result = JSON.parse(response.body)
      expect(result['errors'][0]['message']).to eql('It should be of type Positive Integer')
    end

    it 'should unspam mulitple tickets' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |ticket|
        ticket.update(spam: true)
        ticket_display_ids << ticket.display_id
      end
      post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
      assert_response 204
    end

    it 'should not unspam mulitple for unauthorized tickets' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(spam: false)
        ticket_display_ids << tic.display_id
      end
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == ticket_display_ids
      assert result['errors'][0]['code'] == 'access_denied'
    end

    it 'should spam a ticket' do
      ticket = fetch_ticket
      ticket.update(spam: false)
      put :spam, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 204
      assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).spam == true
    end

    it 'should unspam a ticket' do
      ticket = fetch_ticket
      ticket.update(spam: true)
      put :unspam, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 204
    end

    it 'should spam a existing spam ticket' do
      # The ticket should already be a spam
      ticket = fetch_ticket
      ticket.update(spam: true)
      put :spam, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 204
      assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).spam == true
    end

    it 'should unspam a existing unspammed ticket' do
      # The ticket should already be a unspamed
      ticket = fetch_ticket
      ticket.update(spam: false)
      put :unspam, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 204
    end
  end

  describe '#Assign multiple' do

    before(:each) do
      stub_private_api
    end

    it 'should not bulk assign agent without params' do
      put :assign_multiple, construct_params({})
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('ids', :missing_field),
        bad_request_error_pattern('responder_id', :missing_field)
      ])
    end

    it 'should not bulk assign agent for invalid ticket params' do
      put :assign_multiple, construct_params({ids: ['11'], responder_id: @agent.id})
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
    end

    it 'should not bulk assign agent for invalid agent params' do
      put :assign_multiple, construct_params({ids: [1], responder_id: 0})
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('responder_id', nil, append_msg: 'It should be of type Positive Integer', code: :invalid_value)
      ])
    end

    it 'should not bulk assign agent for invalid group params' do
      put :assign_multiple, construct_params({ids: [1], responder_id: @agent.id, group_id: -1})
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('group_id', nil, append_msg: 'It should be of type Positive Integer', code: :invalid_value)
      ])
    end

    it 'should not bulk assign agent for invalid agent group' do
      invalid_agent_id = Time.now.to_i
      invalid_group_id = Time.now.to_i
      put :assign_multiple, construct_params({ids: [1], responder_id: invalid_agent_id, group_id: invalid_group_id})
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('agent_id', nil, append_msg: I18n.t('itil.change.tasks.invalid_agent'), code: :invalid_value),
        bad_request_error_pattern('group_id', nil, append_msg: I18n.t('cmdb.contract.invalid_group_id'), code: :invalid_value),
        bad_request_error_pattern('agent_group', nil, append_msg: I18n.t('cmdb.import.errors.agent_group_mismatch'), code: :invalid_value)
      ])
    end

    it 'should not bulk assign agent fwhen agent not belongs to group' do
      bulk_assign_group = create_group(@account, { name: 'bulk_assign' })
      put :assign_multiple, construct_params({ids: [1], responder_id: @agent.id, group_id: bulk_assign_group.id})
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('agent_group', nil, append_msg: I18n.t('cmdb.import.errors.agent_group_mismatch'), code: :invalid_value)
      ])
    end

    it 'should bulk assign agent with agent not belongs to tikcet assigned group' do
      group = create_group(@account, { name: 'assign' })
      ticket = create_ticket({ status: 2 }, group)
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: @agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_agent_groups_items'
      group.delete
    end

    # Privilege case for bulk assign
    it 'should throw access denied for bulk assign agent' do
      ticket = create_ticket(ticket_params_hash)
      requester = add_new_user(@account)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(requester.single_access_token, 'X')
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: requester.id})
      expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
    end

    it 'should throw access denied for agent with restricted access' do
      ticket = fetch_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [ticket.display_id]
      assert result['errors'][0]['code'] == 'access_denied'
    end

    it 'should throw access denied for agent with group access' do
      ticket = fetch_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [ticket.display_id]
      assert result['errors'][0]['code'] == 'access_denied'
    end

    it 'should perform bulk assign for agent with access' do
      ticket = create_ticket({ responder_id: @account.id })
      workspace = Account.current.workspaces.create({display_id: ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      restricted_agent.workspace_privileges.create(workspace_id: workspace.display_id)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})
      assert_response 204
    end

    it 'should not update responsder id if invalid agent group' do
      ticket = create_ticket({ responder_id: @account.id })
      allow(controller).to receive(:prepare_tickets_assignment_data).and_return([{}, nil, nil, {}, [Faker::Number.number(digits: 4)]])
      allow_any_instance_of(Helpdesk::Ticket).to receive(:group_id).and_return(Faker::Number.number(digits: 2))
      workspace = Account.current.workspaces.create({ display_id: ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr] })
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties) })
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      restricted_agent.workspace_privileges.create(workspace_id: workspace.display_id)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      ticket.responder_id
      controller.instance_variable_set(:@failed_ids, [])
      put :assign_multiple, params: construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})[:params]
      assert_response 204
    end

    it 'should perform bulk assign for agent belongs to tikcet assigned group' do
      group = create_group_with_agents(@account, agent_list: [@agent.id])
      ticket = create_ticket({ status: 2 , responder_id: @agent.id}, group)
      workspace = @account.workspaces.create({display_id: ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: @agent.id})
      assert_response 204
      ticket.reload
      assert_equal ticket.responder_id, @agent.id
      group.delete
    end

    it 'should perform bulk assign when agent alone' do
      ticket1, ticket2 = create_ticket({ status: 2 , responder_id: @agent.id}), create_ticket({ status: 2 , responder_id: @agent.id})
      workspace = @account.workspaces.create({display_id: ticket1.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      put :assign_multiple, construct_params({ids: [ticket1.display_id, ticket2.display_id], responder_id: @agent.id})
      assert_response 204
      ticket1.reload
      ticket2.reload
      assert_equal ticket1.responder_id, @agent.id
      assert_equal ticket2.responder_id, @agent.id
    end

    it 'should perform bulk assign with agent and group' do
      group = create_group_with_agents(@account, agent_list: [@agent.id])
      ticket1, ticket2 = create_ticket({ status: 2 , responder_id: @agent.id}), create_ticket({ status: 2 , responder_id: @agent.id})
      workspace = @account.workspaces.create({display_id: ticket1.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      put :assign_multiple, construct_params({ids: [ticket1.display_id, ticket2.display_id], responder_id: @agent.id, group_id: group.id})
      assert_response 204
    end

    it 'should throw validation if business rule fails' do
      test_ticket = create_ticket
      create_business_rule({flag: 13})
      put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_business_rules'
      expect(test_ticket.reload.responder_id).not_to eq(@agent.id)
    ensure
      destroy_business_rule
    end

    it 'should throw error if it is invalid responder' do
      test_ticket = create_ticket
      allow(controller).to receive(:invalid_responder?).and_return(true)
      put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_business_agent_ws'
      expect(test_ticket.reload.responder_id).not_to eq(@agent.id)
    end

    it 'should throw error if workspace privilege is violated' do
      test_ticket = create_ticket
      allow(controller).to receive(:workspace_privileges_violated?).and_return(true)
      put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'workspace_configurations_violated'
      expect(test_ticket.reload.responder_id).not_to eq(@agent.id)
    end

    it 'should bulk assign agent when agent and group is mandatory' do
      make_ticket_field('default_group', true)
      make_ticket_field('default_agent', true)
      test_ticket = create_ticket(responder_id: @agent.id)
      workspace = @account.workspaces.create({display_id: test_ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
      assert_response 204
      test_ticket.reload
      assert_equal test_ticket.responder_id, @agent.id
    ensure
      make_ticket_field('default_group', false)
      make_ticket_field('default_agent', false)
    end
  end

  describe '#Pickup cases' do

    before(:each) do
      stub_private_api
    end

    it 'should assign tickets' do
      ticket1, ticket2 = create_ticket({ status: 2 , responder_id: @agent.id}), create_ticket({ status: 2 , responder_id: @agent.id})
      workspace = @account.workspaces.create({display_id: ticket1.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      put :pick_up, construct_params({ids: [ticket1.display_id, ticket2.display_id]})
      assert_response 204
      ticket1.reload
      ticket2.reload
      assert_equal ticket1.responder_id, @agent.id
      assert_equal ticket2.responder_id, @agent.id
    ensure
      ticket1.destroy
      ticket2.destroy
    end

    it 'should assign tickets when account is MSP', account_mode: :msp do
      ticket1, ticket2 = create_ticket({ status: 2 , responder_id: @agent.id, workspace_id: Client.msp_client.display_id}), create_ticket({ status: 2 , responder_id: @agent.id, workspace_id: Client.msp_client.display_id})
      put :pick_up, construct_params({ids: [ticket1.display_id, ticket2.display_id]})
      expect(response).to have_http_status(:no_content)
      ticket1.reload
      ticket2.reload
      expect(ticket1.responder_id).to eq(@agent.id)
      expect(ticket2.responder_id).to eq(@agent.id)
    ensure
      ticket1.destroy
      ticket2.destroy
    end

    it 'should assign only valid tickets' do
      put :pick_up, construct_params({ids: [Time.now.to_i]})
      assert_response 207
    end

    it 'should not assign tickets when business rule is violated' do
      test_ticket = create_ticket
      create_business_rule
      put :pick_up, construct_params({ids: [test_ticket.display_id]})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_business_rules'
    ensure
      destroy_business_rule
      test_ticket&.destroy
    end

    it 'should assign tickets when business rule is success' do
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      test_ticket = create_ticket({ status: 2 , responder_id: @agent.id}, group)
      workspace = @account.workspaces.create({display_id: test_ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
      @agent.workspace_privileges.create(workspace_id: workspace.display_id)
      create_business_rule
      put :pick_up, construct_params({ids: [test_ticket.display_id]})
      assert_response 204
      test_ticket.reload
      assert_equal test_ticket.responder_id, @agent.id
    ensure
      destroy_business_rule
      group.destroy
      test_ticket&.destroy
    end
  end

  describe '#restore' do
    before(:each) { stub_private_api }

    context 'when parent is in deleted state' do
      it 'should not restore child sr ' do
        major_tkt = create_ticket({ticket_type: 'Service Request'})
        child_tkt = create_ticket({ticket_type: 'Service Request'})
        assoicate_parent_child_tickets(major_tkt, child_tkt)
        child_tkt.update({deleted: true, spam: true})
        major_tkt.update(deleted: true)
        put :restore, construct_params({ id: child_tkt.display_id })
        result = JSON.parse(response.body)
        assert_equal result['errors']['parent_ticket']['human_display_id'], major_tkt.human_display_id
        assert_equal result['errors']['parent_ticket']['display_id'], major_tkt.display_id
      ensure
        major_tkt&.destroy
        child_tkt&.destroy
      end
    end

    context 'when parent is in deleted state' do
      it 'should restore child sr' do
        major_tkt = create_ticket({ticket_type: 'Service Request'})
        child_tkt = create_ticket({ticket_type: 'Service Request'})
        assoicate_parent_child_tickets(major_tkt, child_tkt)
        child_tkt.update({deleted: true, spam: true})
        put :restore, construct_params({ id: child_tkt.display_id })
        child_tkt.reload
        assert_response 204
        assert_equal child_tkt.deleted, false
      ensure
        major_tkt&.destroy
        child_tkt&.destroy
      end
    end

    it 'should restore soft deleted tickets' do
      sample_ticket = fetch_ticket
      sample_ticket.update(deleted: true)
      put :restore, construct_params({ id: sample_ticket.display_id })
      assert_response 204
      assert_equal sample_ticket.reload.deleted, false
    end

    it 'should fail to restore the deleted ticket' do
      deleted_ticket = create_ticket({ deleted: true })
      deleted_ticket.priority = 7
      controller.instance_variable_set('@item', deleted_ticket)
      put :restore, params: construct_params({ id: deleted_ticket.display_id })[:params]
      expect(response.status).to eq(400)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq('should be a valid priority')
    end

    it 'should return 400 if params cname is present for restore params' do
      sample_ticket = fetch_ticket
      sample_ticket.update(deleted: true)
      put :restore, params: construct_params({ id: sample_ticket.display_id }, { subject: sample_ticket.subject })[:params]
      assert_response 400
    end
  end

  describe '#restore_multiple (a.k.a. bulk restore)' do
    context 'when invalid ticket_ids are given' do
       it 'should not bulk restore soft deleted tickets' do
         ticket_display_ids = [9281392183, 23981238]
         put :restore_multiple, construct_params({ ids: ticket_display_ids })
         assert_response 207
         response_hash = parse_response(response.body)
         assert_equal 'partial', response_hash['success']
         assert_equal 2, response_hash['total_count']
         assert_equal 0, response_hash['success_count']
         assert_equal 2, response_hash['failed_count']
         assert_equal [9281392183, 23981238], response_hash['errors'][0]['ids']
         assert_equal 'access_denied', response_hash['errors'][0]['code']
       end
     end

    context 'when ticket id is string' do
      it 'should not bulk restore soft deleted tickets ' do
        put :restore_multiple, construct_params({ids: ['1']})
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
      end
    end

    context 'when ticket ids are in invalid format' do
      it 'should not bulk restore soft deleted tickets' do
        put :restore_multiple, construct_params({ids: '[1]'})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end
    end

    it 'should bulk restore soft deleted tickets' do
      ticket_display_ids = tickets(3).each_with_object([]) do |ticket, ticket_display_ids|
        ticket.update(deleted: true)
        ticket_display_ids << ticket.display_id
      end
      put :restore_multiple, construct_params({ids: ticket_display_ids})
      assert_response 204
    end

    it 'should bulk restore soft deleted tickets with partial success' do
      ticket1 = create_ticket(deleted: true)
      ticket2 = create_ticket
      ticket3 = create_ticket
      ticket4 = Time.now.to_i
      ticket_ids = [ticket1.display_id, ticket2.display_id, ticket3.display_id, ticket4]
      put :restore_multiple, construct_params({ids: ticket_ids})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal 'partial', response_hash['success']
      assert_equal 4, response_hash['total_count']
      assert_equal 3, response_hash['success_count']
      assert_equal 1, response_hash['failed_count']
      assert_equal [ticket4], response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
    end

    it 'should bulk restore soft deleted tickets with global access' do
      ticket_display_ids = tickets(3).each_with_object([]) do |ticket, ticket_display_ids|
        ticket.update(deleted: true)
        ticket_display_ids << ticket.display_id
      end
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('0')
      put :restore_multiple, construct_params({ids: ticket_display_ids})
      assert_response 204
    end

    it 'should bulk restore soft deleted tickets with group access' do
      ticket_display_ids = tickets(3).each_with_object([]) do |ticket, ticket_display_ids|
        ticket.update(deleted: true)
        ticket_display_ids << ticket.display_id
      end
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('1')
      put :restore_multiple, construct_params({ids: ticket_display_ids})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal ticket_display_ids, response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
      assert_equal 3, response_hash['total_count']
      assert_equal 0, response_hash['success_count']
      assert_equal 3, response_hash['failed_count']
      ticket_display_ids.each do |id|
        assert Helpdesk::Ticket.find_by(display_id: id).deleted == true
      end
    end

    it 'should restore multiple ticket when ticket list enhancements is false' do
      ticket1 = create_ticket(deleted: true)
      expect(ticket1.reload.deleted).to eq(true)
      ticket_ids = [ticket1.display_id]
      expect_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
      Sidekiq::Testing.inline! do
        put :restore_multiple, params: construct_params({ids: ticket_ids})[:params]
      end
      assert_response 204
    end
  end

  describe '#Delete multiple' do

    before(:each) do
      stub_private_api
    end

    it 'should bulk delete tickets' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      delete :delete_multiple, controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3.display_id}"})
      assert_response 204
    end

    it 'should bulk delete tickets with partial success' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = Time.now.to_i
      delete :delete_multiple, controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3}"})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal 'partial', response_hash['success']
      assert_equal 3, response_hash['total_count']
      assert_equal 2, response_hash['success_count']
      assert_equal 1, response_hash['failed_count']
      assert_equal [ticket3], response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
    end

    it 'should not bulk delete more than 100 tickets' do
      delete :delete_multiple, controller_params({ids: '1,' * 100 + '1'})
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', 'Bulk Actions cannot be applied on more than 100 items')])
    end

    it 'should bulk delete tickets with global access' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('0')
      delete :delete_multiple, controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3.display_id}"})
      assert_response 204
    end

    it 'should bulk delete tickets with group access' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('1')
      delete :delete_multiple, controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3.display_id}"})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
      assert_equal 3, response_hash['total_count']
      assert_equal 0, response_hash['success_count']
      assert_equal 3, response_hash['failed_count']
    end

    it 'should not bulk delete tickets with restricted access' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      ticket3 = create_ticket
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('3')
      delete :delete_multiple, controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3.display_id}"})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
      assert_equal 3, response_hash['total_count']
      assert_equal 0, response_hash['success_count']
      assert_equal 3, response_hash['failed_count']
      assert_equal false, ticket1.reload.deleted
      assert_equal false, ticket2.reload.deleted
      assert_equal false, ticket3.reload.deleted
    end

    it 'should bulk delete tickets with restricted access' do
      ticket_display_ids = tickets(3).each_with_object([]) do |ticket, ticket_display_ids|
        ticket.update(deleted: true)
        ticket_display_ids << ticket.display_id
      end
      @request.env['HTTP_AUTHORIZATION'] = get_authorization('3')
      put :restore_multiple, construct_params({ids: ticket_display_ids})
      assert_response 207
      response_hash = parse_response(response.body)
      assert_equal ticket_display_ids, response_hash['errors'][0]['ids']
      assert_equal 'access_denied', response_hash['errors'][0]['code']
      assert_equal 3, response_hash['total_count']
      assert_equal 0, response_hash['success_count']
      assert_equal 3, response_hash['failed_count']
      ticket_display_ids.each do |id|
        assert Helpdesk::Ticket.find_by(display_id: id).deleted == true
      end
    end
  end

  describe '#Unarchive' do

    before(:each) do
      stub_private_api
    end

    it 'should unarchive ticket' do
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      allow(Lego::ArchivedRecord).to receive(:delete).and_return(true)
      # mocking the lego record
      archive_core = Archive::Core::Ticket.new
      association_data = archive_core.create_archive_entity_body(test_tkt)
      lego_record  = archive_core.add_lego_record(test_tkt, association_data)
      allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
      stub_archived_lego_record(test_tkt.ticket_id)
      expect(@account.archived_tickets.find_by(ticket_id: test_tkt.id)).not_to be_nil
      get :unarchive, construct_params({id: test_tkt.display_id})
      expect(@account.archived_tickets.find_by(ticket_id: test_tkt.id)).to be_nil
      expect(@account.tickets.find_by(id: test_tkt.id).id).to be_eql(test_tkt.id)
    end

    it 'should successfully unarchive ticket when time entries are managed by tt service' do
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(Helpdesk::Archived::Ticket).to receive(:make_bulk_update_request).and_return(nil)
      expect_any_instance_of(Helpdesk::Archived::Ticket).to receive(:tt_handle_parent_workable_type_update).at_least(:once).and_call_original

      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      allow(Lego::ArchivedRecord).to receive(:delete).and_return(true)
      # mocking the lego record
      archive_core = Archive::Core::Ticket.new
      association_data = archive_core.create_archive_entity_body(test_tkt)
      lego_record  = archive_core.add_lego_record(test_tkt, association_data)
      allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
      stub_archived_lego_record(test_tkt.ticket_id)
      expect(@account.archived_tickets.find_by(ticket_id: test_tkt.id)).not_to be_nil
      get :unarchive, construct_params({id: test_tkt.display_id})
      expect(@account.archived_tickets.find_by(ticket_id: test_tkt.id)).to be_nil
      expect(@account.tickets.find_by(id: test_tkt.id).id).to be_eql(test_tkt.id)
    end

    it 'should not unarchive deleted ticket' do
      test_tkt = create_ticket({ticket_type: TicketConstants::INCIDENT, status: 5})
      test_tkt&.destroy
      get :unarchive, construct_params({id: test_tkt.display_id})
      assert_response 404
    ensure
      test_tkt&.destroy
    end

    it 'should unarchive ticket fails' do
      test_tkt = create_ticket({status: 5})
      stub_archived_lego_record(test_tkt.ticket_id)
      allow_any_instance_of(Archive::Core::Ticket).to receive(:unarchive_ticket).and_return(false)
      get :unarchive, construct_params({id: test_tkt.display_id})
      assert_response 500
    ensure
      test_tkt&.destroy
    end

    it 'should render 404 if item is nil' do
      test_tkt = create_ticket({ status: 5 })
      controller.instance_variable_set('@item', nil)
      allow(controller).to receive(:ticket_permission?).and_return(true)
      allow(controller).to receive(:load_object).and_return(true)
      allow(controller).to receive(:after_load_object).and_return(true)
      get :unarchive, params: construct_params({ id: test_tkt.display_id })[:params]
      assert_response 404
    end
  end

  describe '#Close multiple' do

    before(:each) do
      stub_private_api
    end

    it 'should close ticket' do
      ticket = create_ticket
      assert ticket.status != 5
      put :close, construct_params({id: ticket.display_id, version: 'private'})
      assert_response 204
      ticket.reload
      assert ticket.status == 5
    end

    it 'should not close ticket when business rule violated' do
      test_ticket = create_ticket
      create_business_rule
      put :close, construct_params({id: test_ticket.display_id})
      assert_response 422
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_business_rules'
    ensure
      destroy_business_rule
    end

    it 'should not close ticket when resolution note violated' do
      create_resolution_business_rule
      test_ticket = create_ticket({ status: 1, source: 2, resolution: false })
      put :close, construct_params({id: test_ticket.display_id})
      assert_response 422
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_business_rules'
      assert_equal result['errors'][0]['message'], 'Business Rules Violated'
    ensure
      destroy_business_rule
    end

    it 'should close ticket when resolution note added' do
      test_ticket = create_ticket({ responder_id: @agent.id, resolution_notes: 'Resolution notes' })
      put :close, construct_params({id: test_ticket.display_id})
      assert_response 204
      test_ticket.reload
      assert test_ticket.status == 5
    end

    it 'should not close ticket when closure rules violated' do
      test_ticket = create_ticket
      Config.delete_all
      create_closure_rules
      put :close, construct_params({id: test_ticket.display_id})
      assert_response 422
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket.display_id]
      assert result['errors'][0]['code'] == 'violated_closure_rules'
      assert_equal result['errors'][0]['description'].key?('check_ticket_time_tracker'), true
    ensure
      destroy_closure_rules
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        create_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      after do
        destroy_closure_rules
      end

      let(:test_ticket) { create_ticket }

      # it 'should not close ticket when closure rules violated' do
      #   put :close, construct_params({id: test_ticket.display_id})
      #   expect(response).to have_http_status(:unprocessable_entity)
      #   expect(parsed_response['errors'][0]['ids']).to eq([test_ticket.display_id])
      #   expect(parsed_response['errors'][0]['code']).to eq('violated_closure_rules')
      #   expect(parsed_response['errors'][0]['description'].key?('check_ticket_time_tracker')).to be_truthy
      # end
    end

    it 'should not close ticket without filling mandatory fields' do
      ticket_field = Helpdesk::TicketField.find_by(field_type: 'default_group')
      ticket_field.update(required_for_closure: true)
      test_ticket = create_ticket
      put :close, construct_params({id: test_ticket.display_id})
      assert_response 422
      result = JSON.parse(response.body)
      assert_equal result['errors'][0]['ids'], [test_ticket.display_id]
      assert_equal result['errors'][0]['code'], 'mandatory_field_missing'
      assert_equal result['errors'][0]['message'], 'Update required ticket fields'
    ensure
      ticket_field.update(required_for_closure: false)
    end

    it 'should not close ticket by restricted agent' do
      test_ticket = create_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties), modules_scope: {"tickets_scope": '2'}})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      put :close, construct_params({id: test_ticket.display_id})
      response_data = JSON.parse(response.body)
      expect(response_data).to match_json_expression(request_error_pattern(:access_denied))
    end

    it 'should bulk close tickets' do
      multi_tickets = tickets(5)
      ticket_display_ids = []
      multi_tickets.each do |ticket|
        ticket_display_ids << ticket.display_id
      end
      post :close_multiple, construct_params({ids: ticket_display_ids, disable_notification: true, version: 'private'})
      assert_response 204
    end

    it 'should bulk close tickets without notification params' do
      test_ticket1, test_ticket2 = create_ticket, create_ticket
      post :close_multiple, construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id]})
      test_ticket1.reload
      test_ticket2.reload
      assert_response 204
    end

    it 'should not bulk close tickets for invalid params' do
      put :close_multiple, construct_params({ids: ['1']})
      response_data = JSON.parse(response.body)
      expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
    end

    it 'should not bulk close tickets when business rules violated' do
      test_ticket1, test_ticket2 = create_ticket, create_ticket
      create_business_rule
      post :close_multiple, construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket1.display_id, test_ticket2.display_id]
      assert result['errors'][0]['code'] == 'violated_business_rules'
    ensure
      destroy_business_rule
    end

    it 'should not bulk close tickets when closure rules violated' do
      test_ticket1, test_ticket2 = create_ticket, create_ticket
      Config.delete_all
      create_closure_rules
      post :close_multiple, construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})
      assert_response 207
      result = JSON.parse(response.body)
      assert result['errors'][0]['ids'] == [test_ticket1.display_id, test_ticket2.display_id]
      assert result['errors'][0]['code'] == 'violated_closure_rules'
    ensure
      destroy_closure_rules
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:test_ticket1) { create_ticket }
      let(:test_ticket2) { create_ticket }

      before do
        create_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      after do
        destroy_closure_rules
      end

      # it 'should not bulk close tickets when closure rules violated' do
      #   post :close_multiple, construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})
      #   expect(response).to have_http_status(:multi_status)
      #   expect(parsed_response['errors'][0]['ids']).to eq([test_ticket1.display_id, test_ticket2.display_id])
      #   expect(parsed_response['errors'][0]['code']).to eq('violated_closure_rules')
      # end
    end
  end

  describe '#Filter tickets' do

    before_all do
      Workspace.primary_workspace.make_current
      @text_field = create_custom_field_ticket('custom_text_field', :text)
      @dropdown_field = create_custom_field_dropdown(Faker::Lorem.word, ['H &amp; M', 'A &amp; B', "Choice'1"])
    end

    it 'should add workspace id to query if query is blank and workspace id is present' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      get :filter, controller_params(workspace_id: Workspace.primary_workspace.id)
      assert_response 200
      assert parsed_response['tickets'].empty?
    end

    it 'should filter tickets from search' do
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
      query = "\"priority:1 AND urgency:1 AND status:2 AND group_id:3 AND source:1 AND created_at:>'2020-01-01' AND created_at:<'2021-01-01'\""
      get :filter, controller_params(query: query)
      assert_response 200
    end

    it 'should filter tickets when ticket body is not present' do
      test_ticket = create_ticket
      query = "priority:#{test_ticket.priority} AND urgency:#{test_ticket.urgency}"
      test_ticket.ticket_body.destroy
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([test_ticket.reload])
      get :filter, controller_params(query: query.to_json)
      assert_response 200
    ensure
      test_ticket&.destroy
    end

    it 'should not filter tickets with blank query' do
      query = ''
      get :filter, controller_params(query: query)
      assert_response 400
    end

    it 'should filter tickets with OR condition' do
      query = '"status:2 or priority:1 or source:2"'
      get :filter, controller_params(query: query)
      assert_response 200
    end

    it 'should filter non filterable ticket fields' do
      create_ticket({ status: 5})
      create_ticket({custom_field: { @text_field.name => 'dummy'}})
      field_name = ::Ticket::ApiTicketHelper.display_name(@text_field.name)
      allow_any_instance_of(Account).to receive(:non_filterable_ticket_field_reads_enabled?).and_return(false)
      query = "#{field_name}:'dummy' OR status:5".to_json
      get :filter, params: controller_params(query: query)[:params]
      expect(response.status).to eq(200)
    end

    it 'should filter tickets with secret_groups_enabled' do
      @account.add_feature(:secret_groups)
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true)
      # allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true).once
      begin
        group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
        secret_group_ticket = create_ticket({ status: 2 }, group)
        query = '"status:2"'
        get :filter, params: controller_params(query: query, page: 1, per_page: 10)[:params]
        tickets = JSON.parse(response.body)['tickets']
        ticket_ids = tickets.collect { |ticket| ticket['id'] }
        assert_equal ([secret_group_ticket.id] - ticket_ids.compact).empty?, false
        assert_response 200
    ensure
      @account.remove_feature(:secret_groups)
      secret_group_ticket&.destroy
      group.destroy
      end
    end

    it 'should filter tickets with AND condition' do
      query = '"priority:1 AND urgency:1 AND status:2"'
      get :filter, controller_params(query: query)
      result = JSON.parse(response.body)['tickets']
      priority_result = result.collect { |x| x['priority'] }
      urgency_result = result.collect { |x| x['urgency'] }
      status_result = result.collect { |x| x['status'] }
      assert_equal (priority_result.compact - [1]).empty?, true
      assert_equal (urgency_result.compact - [1]).empty?, true
      assert_equal (status_result.compact - [2]).empty?, true
      assert_response 200
    end

    it 'should filter tickets with total tickets count' do
      query = '"status:3"'
      ticket_ids = []
      size = 3
      size.times do
        ticket = create_ticket({status: 3})
        ticket_ids << ticket.id
      end
      result_hash = {'total' => size, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      get :filter, controller_params(query: query)
      result_total = JSON.parse(response.body)['total']
      assert_equal size, result_total
      assert_response 200
    end

    it 'should filter tickets for deleted:false' do
      query = '"deleted:false"'
      get :filter, controller_params(query: query)
      result = JSON.parse(response.body)['tickets']
      deleted_result = result.collect { |x| x['deleted'] }
      assert_equal (deleted_result - [false]).empty?, true
      assert_response 200
    end

    it 'should filter tickets for created_at condition' do
      query = "\"created_at:>'2020-01-01'\""
      get :filter, controller_params(query: query)
      result = JSON.parse(response.body)['tickets']
      deleted_result = result.collect { |x| x['created_at'] > '2020-01-01' }
      assert_equal (deleted_result - [true]).empty?, true
      assert_response 200
    end

    it 'should not filter tickets for invalid field' do
      query = '"*deleted:true"'
      get :filter, controller_params(query: query)
      assert_response 400
    end

    it 'should not filter tickets for invalid query format' do
      query = '"deleted"'
      get :filter, controller_params(query: query)
      assert_response 400
    end

    it 'should not filter tickets for invalid value' do
      query = '"deleted:yes"'
      get :filter, controller_params(query: query)
      assert_response 400
    end

    it 'should filter tickets for updated_at condition' do
      query = "\"updated_at:>'2021-10-01'\""
      get :filter, controller_params(query: query)
      result = JSON.parse(response.body)['tickets']
      ticket_results = result.collect { |x| x['updated_at'] > '2021-10-01' }
      assert_equal (ticket_results - [true]).empty?, true
      assert_response 200
    end

    it 'should filter tickets for updated_at condition with multiple fields' do
      query = "\"status:2 or source:2 AND updated_at:>'2021-09-01' AND updated_at:<'2021-10-01'\""
      get :filter, controller_params(query: query)
      assert_response 200
    end

    it 'should not throw an error when query contains single qoute is present in the search query' do
      query = "\"email:'test'user@fw.com'\""
      user = add_new_user(@account, email: "test'user@fw.com")
      allow_any_instance_of(SearchService::Client).to receive(:query) do |_args1, args2, _args3|
        parsed_query = JSON.parse(args2)['freshquery']
        expect(parsed_query.include?("requester_id: #{user.id}")).to be_truthy
        SearchService::Response.new(Response.new({ 'total' => 0, 'results' => [] }.to_json))
      end
      get :filter, controller_params(query: query)
      assert_response 200
      assert parsed_response['tickets'].empty?
    ensure
      user&.destroy
    end

    it 'should return a matching custom dropdown containing single qoute in the choice name and tag name with valid email' do
      field_name = ::Ticket::ApiTicketHelper.display_name(@dropdown_field.name)
      choice_val = "Choice'1"
      user = User.first
      ticket = create_ticket(custom_fields: { field_name => choice_val })
      query = "#{field_name}:'#{choice_val}' OR tag:'tag'1' OR email:'#{user.email}'"
      allow_any_instance_of(SearchService::Client).to receive(:query) do |_args1, args2, _args3|
        parsed_query = JSON.parse(args2)['freshquery']
        expect(parsed_query.include?("Choice\\'1'")).to be_truthy
        expect(parsed_query.include?("'tag\\'1'")).to be_truthy
        expect(parsed_query.include?("requester_id: #{user.id}")).to be_truthy
        SearchService::Response.new(Response.new({ 'total' => 1, 'results' => [{ 'id' => ticket.id }] }.to_json))
      end
      get :filter, controller_params(query: query.to_json)
      assert_response 200
      expect(parsed_response['total']).to(eq(1))
    ensure
      ticket&.destroy
    end

    it 'should filter tickets with search exception' do
      query = "\"(tag_ids:1 OR tag:'test4')\""
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise(SearchService::Errors::RequestTimedOutException)
      get :filter, controller_params(query: query)
      assert_response 204
    end

    it 'should filter tickets with some random exception' do
      query = "\"(tag_ids:1 OR tag:'test4')\""
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
      get :filter, params: controller_params(query: query)[:params]
      assert_response 204
    end

  end

  describe '#Ticket Filtered index' do

    before(:each) do
      stub_private_api
    end

    it 'should filter tickets with preloaded data' do
      create_custom_fields_and_personalized_view
      Account.current.clear_ticket_fields_from_cache
      Helpdesk::Ticket.where('status != 3').update(status: 3)
      ticket = Helpdesk::Ticket.first
      ticket.update(status: 2, responder_id: @agent.id, deleted: false, spam: false)
      ticket.safe_send('multi_select_fields=', {@ms_lkp_field.name => [Account.current.users.sample.id]})
      ticket.safe_send('lookup_fields=', {@single_lkp_field.name => Account.current.users.sample.id})
      ticket.save
      ticket_ids = []
      ticket_ids << ticket.id
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      post :filtered_index, controller_params(list_headers: :true, filter: 'new_and_my_open')
      assert_response 200
      response = parse_response @response.body
      assert_equal 1, response['data'].size
    end

    it 'should filter tickets with no filter param - default filter in BE' do
      ticket_ids = []
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      post :filtered_index, controller_params
      assert_response 200
    end

    # it 'should filter tickets with workload' do
    #   enable_workload_management
    #   @agent.ticket_personalised_columns_view.destroy if @agent.ticket_personalised_columns_view
    #   Helpdesk::Ticket.update(Helpdesk::Ticket.ids, status: 3)
    #   ticket = Helpdesk::Ticket.first
    #   ticket.assign_attributes(status: 2, responder_id: @agent.id, deleted: false, spam: false)
    #   ticket.save(validate: false)
    #   post :filtered_index, controller_params(list_headers: :true, filter_name: 'wlm')
    #   disable_workload_management
    #   assert_response 200
    #   response = parse_response @response.body
    #   assert_equal 1, response['data'].size
    # end

    it 'should filter tickets with shared with me view and agent ticket sharing enabled' do
      allow_any_instance_of(Account).to receive(:agent_ticket_sharing?).and_return(true)
      create_custom_fields_and_personalized_view
      Account.current.clear_ticket_fields_from_cache
      Helpdesk::Ticket.where('status != 3').update(status: 3)
      ticket = Helpdesk::Ticket.first
      ticket.update(status: 2, responder_id: @agent.id, deleted: false, spam: false)
      ticket.sharer_subscriptions.create(user_id: @agent.id)
      ticket.safe_send('multi_select_fields=', {@ms_lkp_field.name => [Account.current.users.sample.id]})
      ticket.safe_send('lookup_fields=', {@single_lkp_field.name => Account.current.users.sample.id})
      ticket.save
      ticket_ids = []
      ticket_ids << ticket.id
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      fql_query = "((deleted:false)) AND ((spam:false)) AND ((workspace_id:#{Workspace.current.id}))"
      allow_any_instance_of(Filter::TicketEsFilter).to receive(:get_listview_document).with(fql_query) # verify fql_query
      post :filtered_index, controller_params(list_headers: :true, filter_name: 'ticket_shared_with_me')
      assert_response 200
      response = parse_response @response.body
      assert_equal 1, response['data'].size
    end

    it 'should filter tickets with tags from search' do
      @account.tags.destroy_all
      Account.current.clear_ticket_fields_from_cache
      @account.clear_all_ticket_custom_fields
      tag = FactoryBot.create(:tag, name: 'testtag1')
      ticket_ids = []
      3.times do
        ticket = create_ticket
        FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
        ticket_ids << ticket.id
      end
      result_hash = {'total' => 3, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      data_hash = [ {'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'is_greater_than', 'value' => 'six_months' },
                    {'condition' => 'status', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => '2' },
                    {'condition' => 'helpdesk_tags.name', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => 'testtag1' }
                  ].to_json
      post :filtered_index, controller_params(list_headers: :true, filter: 'new_and_my_open', data_hash: data_hash)
      assert_response 200
      response = parse_response @response.body
      assert_equal 3, response['data'].size
    ensure
      @account.tags.destroy_all
    end

    it 'should filter tickets with tags with comma filter from search' do
      @account.tags.destroy_all
      Account.current.clear_ticket_fields_from_cache
      @account.clear_all_ticket_custom_fields
      tag = FactoryBot.create(:tag, name: 'testtag1,testtag2')
      ticket_ids = []
      3.times do
        ticket = create_ticket
        FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
        ticket_ids << ticket.id
      end
      result_hash = {'total' => 3, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      data_hash = [ {'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'is_greater_than', 'value' => 'six_months' },
                    {'condition' => 'status', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => '2' },
                    {'condition' => 'helpdesk_tags.name', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => 'testtag1$$$testtag2' }
                  ].to_json
      post :filtered_index, controller_params(list_headers: :true, filter: 'new_and_my_open', data_hash: data_hash)
      assert_response 200
      response = parse_response @response.body
      assert_equal 3, response['data'].size
    ensure
      @account.tags.destroy_all
    end

    it 'should filter tickets with tags from search with repagination' do
      @account.tags.destroy_all
      result_hash = {'total' => 0, 'results' => []}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      data_hash = [ {'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'is_greater_than', 'value' => 'six_months' },
                    {'condition' => 'status', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => '2' },
                    {'condition' => 'helpdesk_tags.name', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => 'testtag2' }
                  ].to_json

      ticket_ids = []
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      post :filtered_index, controller_params(list_headers: :true, filter: 'new_and_my_open', data_hash: data_hash, page: '3')
      assert_response 200
      response = parse_response @response.body
      assert_equal 0, response['data'].size
    ensure
      @account.tags.destroy_all
    end

    it 'should filter tickets with tags and custom fields from search' do
      @account.tags.destroy_all
      @account.clear_all_ticket_custom_fields
      tag = FactoryBot.create(:tag, name: 'testtag1')
      create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'])
      ticket_ids = []
      3.times do
        ticket = create_ticket(custom_fields: { 'test_custom_dropdown' => 'Get Smart' })
        FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
        ticket_ids << ticket.id
      end
      result_hash = {'total' => 3, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      data_hash = [ {'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'is_greater_than', 'value' => 'six_months' },
                    {'condition' => 'status', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => '2' },
                    {'condition' => 'helpdesk_tags.name', 'operator' => 'is_in', 'ff_name' => 'default', 'value' => 'testtag1' },
                    {'condition' => 'test_custom_dropdown', 'operator' => 'is', 'ff_name' => 'default', 'value' => 'Get Smart' }
      ].to_json
      post :filtered_index, controller_params(list_headers: :true, filter: 'new_and_my_open', data_hash: data_hash)
      assert_response 200
      response = parse_response @response.body
      assert_equal 3, response['data'].size
    ensure
      @account.tags.destroy_all
    end
  end

  describe '#Ticket Export' do

    before(:each) do
      stub_private_api
    end

    it 'should export csv of tickets with valid workspace id' do
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end

    it 'should return limit reached response if export is already in progress' do
      user = add_new_user(@account, email: 'testuseronboarding@yop12mail.com')
      allow(User).to receive(:current).and_return(user)
      data_export1 = @account.data_exports.new(user_id: user.try(:id), source: DataExport::EXPORT_TYPE[:archive_ticket], status: DataExport::EXPORT_STATUS[:started])
      data_export2 = @account.data_exports.new(user_id: user.try(:id), source: DataExport::EXPORT_TYPE[:archive_ticket], status: DataExport::EXPORT_STATUS[:started])
      data_export3 = @account.data_exports.new(user_id: user.try(:id), source: DataExport::EXPORT_TYPE[:archive_ticket], status: DataExport::EXPORT_STATUS[:started])
      data_export1.save!
      data_export2.save!
      data_export3.save!
      export_params = export_params_constructor
      export_params[:filter_name] = 'archived_tickets'
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      assert_response 302
      expect(JSON.parse(response.body)['message']).to eq('Cannot run more than 3 archived ticket exports per account at a time. Please try again later.')
    end

    it 'should export archived ticket if limit is not reached' do
      scope = { tickets_scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      privilege = %w(manage_tickets export_tickets)
      user = add_agent_with_privilege_scope(privilege, scope)
      data_export1 = @account.data_exports.new(user_id: user.try(:id), source: DataExport::EXPORT_TYPE[:archive_ticket], status: DataExport::EXPORT_STATUS[:completed])
      data_export1.save!
      export_params = export_params_constructor
      export_params[:filter_name] = 'archived_tickets'
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end

    it 'should should not sanitize global ws filter if workspace is not multi workspace mode' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      scope = { tickets_scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      privilege = %w(manage_tickets export_tickets)
      user = add_agent_with_privilege_scope(privilege, scope)
      allow(User).to receive(:current).and_return(user)
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'workspace_id', operator: 'is_not', value: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, type: 'default' }]
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, format: 'csv'))[:params]
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['data_hash'][0], { 'condition' => 'workspace_id', 'operator' => 'is_not', 'value' => 1, 'ff_name' => 'default' }
    end

    it 'should sanitize global ws filter if workspace had multi workspace mode' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(controller).to receive(:main_portal?).and_return(false)
      scope = { tickets_scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      privilege = %w(manage_tickets export_tickets)
      user = add_agent_with_privilege_scope(privilege, scope)
      allow(User).to receive(:current).and_return(user)
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'workspace_id', operator: 'is_not', value: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, type: 'default' }]
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, format: 'csv'))[:params]
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['data_hash'][0], { 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => ['2'], 'ff_name' => 'default' }
    end

    it 'should export csv of primary workspace tickets if nil workspace id is passed' do
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: nil, format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end

    it 'should not export csv of tickets with invalid workspace id' do
      post :export, params: construct_params( export_params_constructor, export_params_constructor.merge(workspace_id: Faker::Number.number(digits: 3).to_i, format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('js_translations.workspace.validation.invalid_workspace_id'))])
    end

    it 'should not export csv of tickets with invalid format' do
      export_params = export_params_constructor
      post :export, construct_params(export_params, export_params.merge(format: 'invalid_format'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_format', "It should be in the 'csv, xlsx' format")])
    end

    it 'should not export csv of tickets with invalid format type' do
      export_params = export_params_constructor
      post :export, construct_params(export_params, export_params.merge(format: 123))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('format', 'The value provided is of type Integer.It should be of type String', { code: 'datatype_mismatch' })])
    end

    it 'should not export csv of tickets with invalid filter type' do
      export_params = export_params_constructor
      export_params[:ticket_state_filter] = 123
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ticket_state_filter', 'The value provided is of type Integer.It should be of type String', { code: 'datatype_mismatch' })])
    end

    it 'should not export csv of tickets with invalid export field type' do
      export_params = export_params_constructor
      export_params[:export_fields] = 123
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('export_fields', 'The value provided is of type Integer.It should be of type key/value pair', { code: 'datatype_mismatch' })])
    end

    it 'should not export csv of tickets with invalid date filter' do
      export_params = export_params_constructor
      export_params[:date_filter] = 123
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('date_filter', "It should be one of these values: '30,7,1,4'")])
    end

    it 'should not export csv of tickets with custom date filter with empty dates' do
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: '', end_date: '')
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('start_date', 'It should not be blank as this is a mandatory field'),
        bad_request_error_pattern('end_date', 'It should not be blank as this is a mandatory field')
      ])
    end

    it 'should not export csv of tickets with invalid date format' do
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: 'invalid_format', end_date: 'invalid_format')
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([
        bad_request_error_pattern('start_date', "It should be a valid date in the 'combined date and time ISO8601' format"),
        bad_request_error_pattern('end_date', "It should be a valid date in the 'combined date and time ISO8601' format")
      ])
    end

    it 'should not export csv of tickets with invalid filter' do
      export_params = export_params_constructor
      export_params[:ticket_state_filter] = 'invalid_filter_type'
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_filter', 'Invalid filter, It should be a valid filter')])
    end

    it 'should not export csv of tickets with invalid fields' do
      export_params = export_params_constructor
      export_params[:export_fields].merge!(invalid_field1: 'invalid_field1', invalid_field2: 'invalid_field2')
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_field', 'Unexpected/invalid field in request', { code: 'invalid_field' })])
    end

    it 'should export csv of tickets with valid custom fields' do
      Sidekiq::Worker.clear_all
      field_alias = 'test_custom_dropdown'
      field_alias_with_account_id = "#{field_alias}_#{@account.id}"
      custom_field = create_custom_field_dropdown(field_alias)
      custom_field.reload
      create_ticket(custom_field: {field_alias_with_account_id => custom_field.picklist_values.first.value})
      export_params = export_params_constructor
      export_params[:custom_fields] = {"#{custom_field.label}": 'custom_dropdown'}
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      export_params[:export_fields].merge!("#{custom_field.name}": 'custom_dropdown')
      assert_response 202
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    ensure
      custom_field.destroy
    end

    it 'should export csv of tickets with custom timeline' do
      Sidekiq::Worker.clear_all
      create_ticket
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: '2020-12-11', end_date: '2021-01-11')
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 202
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end

    it 'should not export csv of tickets with invalid data hash format' do
      export_params = export_params_constructor
      export_params[:data_hash] = 123
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('data_hash', 'The value provided is of type Integer.It should be of type Array', { code: 'datatype_mismatch' })])
    end

    it 'should not export csv of tickets with invalid data hash format string' do
      export_params = export_params_constructor
      export_params[:data_hash] = ['test']
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql('It should be of type key/value pair')
    end

    it 'should export csv of tickets with empty data hash' do
      Sidekiq::Worker.clear_all
      create_ticket
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 202
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end

    it 'should not export csv of tickets with invalid condition param in data hash' do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 1234, operator: 'is_greater_than', value: 'six_months'}]
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('data_hash[0]', 'condition: The value provided is of type Integer.It should be of type String')])
    end

    it 'should not export csv of tickets with invalid operator param in data hash' do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'created_at', operator: 'test', value: 'six_months'}]
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql("operator: It should be one of these values: '#{Ticket::TicketFilterConstants.all_operators.join(',')}' & type: is invalid")
    end

    it 'should not export csv of tickets with invalid value param in data hash' do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'created_at', operator: 'is_greater_than'}]
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 400
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('data_hash[0]', 'value: This field cannot be empty & type: is invalid')])
    end

    it 'should export csv of tickets with custom field name as start_date' do
      Sidekiq::Worker.clear_all
      field_alias = 'start_date'
      field_alias_with_account_id = "#{field_alias}_#{@account.id}"
      custom_field = create_custom_field_dropdown(field_alias)
      custom_field.reload
      create_ticket(custom_field: {field_alias_with_account_id => custom_field.picklist_values.first.value})
      export_params = export_params_constructor
      export_params[:custom_fields] = {"#{custom_field.label}": 'custom_dropdown'}
      export_params[:export_fields].merge!("#{custom_field.name}": 'custom_dropdown')
      export_params.merge!(date_filter: '4', start_date: '2020-12-11', end_date: '2021-01-11')
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 202
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
      ensure
        custom_field.destroy
    end

    it 'should export csv of tickets without filter - ember' do
      Sidekiq::Worker.clear_all
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, params: construct_params(export_params, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
    end

    it 'should export csv of tickets with filter - ember' do
      Sidekiq::Worker.clear_all
      export_params = export_params_constructor
      export_params[:filter] = 'all_tickets'
      post :export, params: construct_params(export_params, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
    end

    it 'should export tickets with status page incident (published, not published) in data hash' do
      @account.features.status_page.create
      Sidekiq::Worker.clear_all
      create_ticket({ status: 1, source: 2, responder_id: @agent.id, status_page_ref_id: Faker::Number.number(digits: 8) })
      export_params = export_params_constructor
      export_params[:data_hash] = [{ condition: 'status_page_incident_id', 'operator': 'is_provided', 'type': 'default', 'value': 'is_provided' }]
      post :export, params: construct_params(export_params, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['data_hash'][0]['condition']).to be_eql("helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}")
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params[:export_fields].stringify_keys)
      @account.features.status_page.destroy
    end

    context 'when multiple workspace ids is present in data hash' do
      let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
      let(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }
      let(:workspace_filter_value) { workspaces.map { |ws| { id: ws.display_id.to_s } } }
      let(:new_role) { @account.roles.find_by(name: 'IT Agent') }
      let(:export_params_with_workspace_filter) do
        export_params_constructor.tap do |params|
          params[:data_hash] = [{
            condition: 'workspace_id',
            operator: 'is_in',
            type: 'default',
            value: workspace_filter_value
          }]
        end
      end

      let!(:add_user_to_ws) do
        workspaces.each do |ws|
          workspace_info = [{
            workspace: ws,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
          }]
          add_user_to_workspace(@agent, workspace_info)
        end
      end

      before do
        Account.current.enable_msp_ws_multi_select!
      end

      after do
        Account.current.clear_msp_ws_multi_select!
      end

      shared_examples 'exports tickets with workspace filter' do
        it 'should accepts export request and enqueues job with correct parameters' do
          allow(SidekiqWorker).to receive(:enqueue)
          post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
          expect(response).to have_http_status(:accepted)
          expect(SidekiqWorker).to have_received(:enqueue).with(Export::TicketsExport, anything)
        end
      end

      context 'when account is in ITSM' do
        include_examples 'exports tickets with workspace filter'
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'exports tickets with workspace filter'
      end

      context 'when user has access to partial workspace' do
        it 'should accepts export request and enqueues job with correct parameters' do
          allow(SidekiqWorker).to receive(:enqueue)
          export_params_with_workspace_filter[:data_hash][0][:value] = workspace_filter_value.tap do |value|
            value << { id: new_workspace.display_id.to_s }
          end
          post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
          expect(response).to have_http_status(:accepted)
          expect(SidekiqWorker).to have_received(:enqueue).with(Export::TicketsExport, anything)
        end
      end

      context 'when user has no access workspace' do
        it 'should throw error' do
          export_params_with_workspace_filter[:data_hash][0][:value] = [{ id: new_workspace.display_id.to_s }]
          post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
        end
      end
    end

    context 'when account is MSP', account_mode: :msp do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
          @account.enable_msp_ws_multi_select!
        end

        after do
          @account.clear_msp_client_acl!
          @account.clear_msp_ws_multi_select!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets export_tickets]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:clients) { Array.new(3) { create_client } }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: workspace_info }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:note) { create_note(user_id: user.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], incoming: true) }
        let(:workspace_info) { [] }
        let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
        let(:workspace_filter_value) { clients.map { |ws| { id: ws.display_id.to_s } } }
        let(:export_params_with_workspace_filter) do
          export_params_constructor.tap do |params|
            params[:data_hash] = [{
              condition: 'workspace_id',
              operator: 'is_in',
              type: 'default',
              value: workspace_filter_value
            }]
          end
        end
        before do
          login_as(user)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'accepts export request and enqueues job with correct parameters' do
            post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
            expect(response).to have_http_status(:accepted)
            expect(SidekiqWorker).to have_received(:enqueue).with(Export::TicketsExport, anything)
          end
        end

        context 'when user has access to one of the clients in filter' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: clients.first.display_id, assignment_scope: scope }
            ]
          end

          it 'accepts export request and enqueues job with correct parameters' do
            post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
            expect(response).to have_http_status(:accepted)
            expect(SidekiqWorker).to have_received(:enqueue).with(Export::TicketsExport, anything)
          end
        end

        context 'when user has access to all the clients in filter' do
          let(:user_role_attributes) do
            clients.map do |client|
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            end
          end

          it 'accepts export request and enqueues job with correct parameters' do
            post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
            expect(response).to have_http_status(:accepted)
            expect(SidekiqWorker).to have_received(:enqueue).with(Export::TicketsExport, anything)
          end
        end

        context 'when user has access to different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'throws error' do
            post :export, params: construct_params(export_params_with_workspace_filter, export_params_with_workspace_filter.merge(format: 'csv'))[:params]
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
          end
        end
      end
    end

    context 'when post post incident report filter is present' do
      before(:each) do
        @account.clear_account_features_cache
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
        Current::MajorIncident.mim_event!
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        allow(CloudAdapter::Storage).to receive(:delete)
      end

      it 'should export tickets with status page incident (published, not published) in data hash' do
        Sidekiq::Worker.clear_all
        test_ticket = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
        FactoryBot.create(:post_incident_report, ticket_id: test_ticket.id, updated_by: @agent.id, workspace_id: test_ticket.workspace_id)
        export_params = export_params_constructor
        export_params[:data_hash] = [{ condition: 'post_incident_report', 'operator': 'is_provided', 'type': 'default', 'value': 'is_provided' }]
        post :export, params: construct_params(export_params, export_params.merge(format: 'csv'))[:params]
        expect(response).to have_http_status(202)
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
        expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['data_hash'][0]['condition']).to be_eql('post_incident_reports.ticket_id')
        expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params[:export_fields].stringify_keys)
      end
    end

    it 'should export csv of tickets with resolution notes' do
      Sidekiq::Worker.clear_all
      create_ticket({ status: 1, source: 2, responder_id: @agent.id, resolution_notes: 'Resolution notes' })
      export_params = export_params_constructor
      export_params[:export_fields][:resolution_notes_data] = 'Resolution Notes'
      post :export, construct_params(export_params, export_params.merge(format: 'csv'))
      assert_response 202
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
      assert_equal Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields'], export_params[:export_fields].stringify_keys
    end
  end

  describe '#Create child Ticket' do

    describe 'when account mode is MSP', account_mode: :msp do
      let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:user_role_attributes2) do
        [
          { role_id: agent_data_role1.id, workspace_id: client2.display_id }
        ]
      end
      let(:user_role_attributes1) do
        [
          { role_id: agent_data_role1.id, workspace_id: major_tkt.workspace_id }
        ]
      end
      let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }
      let(:major_tkt) { fetch_ticket }
      let(:agent) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
      let(:params) { ticket_params_hash }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: major_tkt.id)&.destroy
      end

      it 'should create child ticket if the agent is part of the client' do
        params.merge!(responder_id: agent.id, group_id: nil, workspace_id: major_tkt.workspace_id)
        post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, params)
        expect(response).to have_http_status(:created)
        expect(parsed_response['ticket']['responder_id']).to eq(agent.id)
      end

      it 'should not create child ticket if the agent is not part of the client' do
        params.merge!(responder_id: agent2.id, group_id: nil, workspace_id: major_tkt.workspace_id)
        post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, params)
        expect(response).to have_http_status(:bad_request)
        expect(parse_response(response.body)['errors'].first['message']).to include("User does not have access to the workspace ID - #{major_tkt.workspace.display_id}")
      end
    end

    describe 'when account mode is ITSM' do
      let(:workspace2) { create_workspace({ primary: false }) }
      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:user_role_attributes1) do
        [
          { role_id: agent_data_role1.id, workspace_id: workspace2.display_id }
        ]
      end
      let(:agent) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace2.display_id }]}) }
      let(:major_tkt) { fetch_ticket }
      let(:params) { ticket_params_hash }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: major_tkt.id)&.destroy
      end

      it 'should not create child ticket if the agent is not part of the workspace' do
        params.merge!(responder_id: agent.id, group_id: nil, workspace_id: major_tkt.workspace_id)
        post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, params)
        expect(response).to have_http_status(:bad_request)
        expect(parse_response(response.body)['errors'].first['message']).to include("User does not have access to the workspace ID - #{major_tkt.workspace.display_id}")
      end
    end

    it 'should create child ticket' do
      major_tkt = fetch_ticket
      Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: major_tkt.id)&.destroy
      post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, ticket_params_hash)
      created_ticket = Helpdesk::Ticket.last
      assert_equal created_ticket.major_ticket.id, major_tkt.id
      assert_response 201
    end

    it 'should create child ticket return skill_name' do
      stub_public_api
      allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      major_tkt = fetch_ticket
      Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: major_tkt.id)&.destroy
      post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id, include: 'skill' }, ticket_params_hash)
      created_ticket = Helpdesk::Ticket.last
      assert_equal created_ticket.major_ticket.id, major_tkt.id
      assert_response 201
      expect(JSON.parse(response.body)['ticket']['skill']).to be_nil
    end

    it 'should not create child ticket with business rules enabled' do
      @account.features.business_rules.create
      allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
      create_business_rule({rule_data: { action_data: { action: [{name: ['add_child_ticket'], property: 'disable', rule_type: 3 }] }, condition_data: { all: nil }}})
      major_tkt = create_ticket(ticket_params_hash)
      post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, ticket_params_hash)
      response_data = parse_response(@response.body)
      assert_response 400
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql('Business Rules Violated - child ticket creation is not allowed')
    end

    it 'should not create child ticket for deleted ticket' do
      sample_tkt = create_ticket
      sample_tkt.deleted = true
      sample_tkt.save!
      post :create, construct_params({ actual_action: 'create_child_ticket', id: sample_tkt.display_id }, ticket_params_hash)
      assert_response 403
    ensure
      sample_tkt.destroy
    end

    it 'should not create child ticket for spam ticket' do
      sample_tkt = create_ticket
      sample_tkt.spam = true
      sample_tkt.save!
      post :create, construct_params({ actual_action: 'create_child_ticket', id: sample_tkt.display_id }, ticket_params_hash)
      assert_response 403
    ensure
      sample_tkt.destroy
    end

    it 'should not create child ticket with invalid_parent' do
      post :create, construct_params({ actual_action: 'create_child_ticket', id: -1 }, ticket_params_hash)
      result = parse_response(@response.body)
      expect(result['message']).to eql('There is no valid ticket which corresponds to the given id: -1')
      assert_response 403
    end

    it 'should create child ticket for SR' do
      service_request = get_ticket(create_service_request)
      post :create, construct_params({ actual_action: 'create_child_ticket', id: service_request.display_id }, ticket_params_hash)
      parse_response(@response.body)
      assert_response 201
    ensure
      service_request&.destroy
    end

    it 'should not create child ticket for an existing child_tkt' do
      parent_ticket = create_ticket
      child_ticket = create_ticket
      parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id).save
      post :create, construct_params({ actual_action: 'create_child_ticket', id: child_ticket&.display_id  }, ticket_params_hash)
      assert_response 403
      result = parse_response(@response.body)
      expect(result['message']).to eql('Nesting of a child ticket under another child ticket is not allowed')
    ensure
      parent_ticket&.destroy
      child_ticket&.destroy
    end

    it 'should create child ticket through private api' do
      major_tkt = fetch_ticket
      Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: major_tkt.id)&.destroy
      stub_private_api
      allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
      post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, ticket_params_hash)
      created_ticket = Helpdesk::Ticket.last
      assert_equal created_ticket.major_ticket.id, major_tkt.id
      assert_response 200
    ensure
      stub_public_api
    end

    it 'should create child ticket with requester as email along with firstname and lastname' do
      stub_private_api
      tkt = create_ticket
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      email = Faker::Internet.email
      params = ticket_params_hash
      params[:email] = "#{first_name} #{last_name} <#{email}>"
      allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
      post :create, construct_params({ actual_action: 'create_child_ticket', id: tkt.display_id }, params)
      assert_response 200
      tkt = @account.tickets.find_by(subject: params[:subject])
      assert_equal tkt.requester.email, email
      assert_equal tkt.requester.name, "#{first_name} #{last_name}"
      assert_equal tkt.requester.first_name, first_name
      assert_equal tkt.requester.last_name, last_name
    ensure
      stub_public_api
    end

    it 'should create child ticket when ticket type is alert' do
      parent_tkt = create_ticket
      parent_tkt.ticket_type = 'Alert'
      parent_tkt.save(validate: false)
      stub_private_api
      set_authorization_nil
      params = ticket_params_hash
      post :create, construct_params({ actual_action: 'create_child_ticket', id: parent_tkt.display_id }, params)
      assert_response 200
      tkt = @account.tickets.find_by(subject: params[:subject])
      expect(tkt).not_to be_nil
      assert_equal tkt.ticket_type, params[:type]
    ensure
      stub_public_api
      parent_tkt.destroy
    end

    it 'should create child ticket in workspace' do
      enable_esm
      give_access_for_workspaces
      @account.make_current
      stub_private_api
      ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})

      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: ticket.id)&.destroy
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
      post :create, construct_params({ actual_action: 'create_child_ticket', id: ticket.display_id, workspace_id: ticket.workspace_id }, ticket_params_hash)
      assert_response 200
    end

    describe 'Parent child ticket enhancements when flag is enabled' do
      before do
        give_access_for_workspaces
        stub_private_api
        @account.make_current
        @agent.make_current

        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_ticket_type).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      end

      describe 'Parent INC' do
        before do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          @ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
        end

        it 'should allow creating CASE child ticket' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Case'}))
          assert_response 200
        end

        it 'should allow creating Request child ticket' do
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: legal_ws.display_id, type: 'Request'}))
          assert_response 200
        end

        it 'should allow creating Query child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Query'}))
          assert_response 200
        end

        it 'should allow creating Issue child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          issue_type = @incident_type.deep_dup
          issue_type.value = TicketConstants::ISSUE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([issue_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Issue'}))
          assert_response 200
        end

        it 'should throw access denied error if user does not have ticket permission' do
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
          test_ticket = create_ticket
          post :create, construct_params({ actual_action: 'create_child_ticket', id: test_ticket.display_id })
          expect(JSON.parse(response.body)['code']).to eq('access_denied')
          expect(response).to have_http_status(403)
        end
      end

      describe 'Parent Case' do
        before do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(false)
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          @ticket = create_ticket({workspace_id: hr_ws.display_id, ticket_type: 'Case'})
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        end

        it 'should allow creating INC child ticket' do
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Incident'}))
          assert_response 200
        end

        it 'should allow creating Request child ticket' do
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: legal_ws.display_id, type: 'Request'}))
          assert_response 200
        end

        it 'should allow creating Query child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Query'}))
          assert_response 200
        end

        it 'should allow creating Issue child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          issue_type = @incident_type.deep_dup
          issue_type.value = TicketConstants::ISSUE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([issue_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Issue'}))
          assert_response 200
        end
      end

      describe 'Parent Query' do
        before do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(false)
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          @ticket = create_ticket({workspace_id: custom_ws.display_id, ticket_type: 'Query'})
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        end

        it 'should allow creating INC child ticket' do
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Incident'}))
          assert_response 200
        end

        it 'should allow creating CASE child ticket' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Case'}))
          assert_response 200
        end

        it 'should allow creating Request child ticket' do
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: legal_ws.display_id, type: 'Request'}))
          assert_response 200
        end

        it 'should allow creating Issue child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          issue_type = @incident_type.deep_dup
          issue_type.value = TicketConstants::ISSUE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([issue_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Issue'}))
          assert_response 200
        end
      end

      describe 'Parent Request' do
        before do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(false)
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          @ticket = create_ticket({workspace_id: legal_ws.display_id, ticket_type: 'Request'})
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        end

        it 'should allow creating INC child ticket' do
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Incident'}))
          assert_response 200
        end

        it 'should allow creating CASE child ticket' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Case'}))
          assert_response 200
        end

        it 'should allow creating Query child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Query'}))
          assert_response 200
        end

        it 'should allow creating Issue child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          issue_type = @incident_type.deep_dup
          issue_type.value = TicketConstants::ISSUE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([issue_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Issue'}))
          assert_response 200
        end
      end

      describe 'Parent Issue' do
        before do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(false)
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
          issue_type = @incident_type.deep_dup
          issue_type.value = TicketConstants::ISSUE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([issue_type])
          @ticket = create_ticket({workspace_id: custom_ws.display_id, ticket_type: 'Issue'})
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        end

        it 'should allow creating INC child ticket' do
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Incident'}))
          assert_response 200
        end

        it 'should allow creating CASE child ticket' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Case'}))
          assert_response 200
        end

        it 'should allow creating Query child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Query'}))
          assert_response 200
        end

        it 'should allow creating Request child ticket' do
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: legal_ws.display_id, type: 'Request'}))
          assert_response 200
        end
      end

      describe 'Parent Major Incident' do
        before do
          @account.features.major_incident.create
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
          mi_type = @incident_type.deep_dup
          mi_type.value = TicketConstants::MAJOR_INCIDENT
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([mi_type])
          Current::MajorIncident.mim_event!
          @ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id, ticket_type: 'Major Incident'})
          RequestStore[:mim_event] = nil
          Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
          allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        end

        after do
          @account.features.major_incident.destroy
        end

        it 'should allow creating INC child ticket' do
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: Workspace.primary_workspace_display_id})
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Incident'}))
          assert_response 200
        end

        it 'should allow creating CASE child ticket' do
          hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
          case_type = @incident_type.deep_dup
          case_type.value = TicketConstants::CASE
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([case_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Case'}))
          assert_response 200
        end

        it 'should allow creating Query child ticket' do
          custom_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:blank_template], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: custom_ws.display_id})
          query_type = @incident_type.deep_dup
          query_type.value = TicketConstants::QUERY
          allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([query_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: custom_ws.display_id, type: 'Query'}))
          assert_response 200
        end

        it 'should allow creating Request child ticket' do
          legal_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:legal], state: Workspace::WORKSPACE_STATE[:active])
          add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: legal_ws.display_id})
          request_type = @incident_type.deep_dup
          request_type.value = TicketConstants::REQUEST
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([request_type])
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
          post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: legal_ws.display_id, type: 'Request'}))
          assert_response 200
        end
      end
    end

    describe 'create child ticket when parent ticket sr' do
      before do
        give_access_for_workspaces
        stub_private_api
        @account.make_current
        @agent.make_current

        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_ticket_type).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        @ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
        Helpdesk::MajorMinorTicket.find_by(minor_ticket_id: @ticket.id)&.destroy
        allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        @sr_ticket_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Service Request' }
      end

      it 'should allow creating INCIDENT child ticket for parent SR' do
        hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
        add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: hr_ws.display_id})
        inc_type = @sr_ticket_type.deep_dup
        inc_type.value = TicketConstants::INCIDENT
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([inc_type])
        post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: hr_ws.display_id, type: 'Incident'}))
        assert_response 200
      end

      it 'should allow creating MajorIncident child ticket for parent SR' do
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type])
        add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets edit_ticket_properties], workspace_display_id: Workspace.primary_workspace_display_id})
        mi_type = @sr_ticket_type.deep_dup
        mi_type.value = TicketConstants::MAJOR_INCIDENT
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([mi_type])
        post :create, construct_params({ actual_action: 'create_child_ticket', id: @ticket.display_id }, ws_ticket_params_hash(options: {workspace_id: Workspace.primary_workspace_display_id, type: 'Major Incident'}))
        assert_response 200
      end
    end

    it 'should not create child ticket without edit_ticket_properties permission' do
      major_tkt = fetch_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(helpdesk_actions)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      post :create, construct_params({ actual_action: 'create_child_ticket', id: major_tkt.display_id }, ticket_params_hash)
      assert_response 403
    end
  end

  describe '#view child Ticket' do
    it 'renders ticket details along with child tickets' do
      major_tkt = create_ticket
      child_tkt = create_ticket
      assoicate_parent_child_tickets(major_tkt, child_tkt)
      get :show, controller_params(id: major_tkt.display_id, include: 'related_tickets')
      result = JSON.parse(response.body)
      assert_response 200
      assert_equal result['ticket']['related_tickets']['child_ids'].first, child_tkt.display_id
    ensure
      major_tkt&.destroy
      child_tkt&.destroy
    end
  end

  describe '#update ticket which has child tickets: ' do
    describe 'Ticket type change scenarios - ' do
      context 'Ticket type conversion' do

        it 'should not destroy child association for INC to SR' do
          major_tkt = create_ticket
          child_tkt = create_ticket
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: major_tkt.display_id }, { type: 'Service Request' })
          assert_response 200
          assert major_tkt.reload.minor_tickets_association.present?
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should not destroy child association for SR to INC' do
          major_tkt = create_ticket(ticket_type: 'Service Request')
          child_tkt = create_ticket
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          Sidekiq::Testing.inline! do
            put :update, construct_params({ id: major_tkt.display_id }, { type: 'Incident' })
            assert_response 200
            assert major_tkt.reload.minor_tickets.present?
          end
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should not destroy parent association for SR to INC' do
          major_tkt = create_ticket
          child_tkt = create_ticket(ticket_type: 'Service Request')
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: child_tkt.display_id }, { type: 'Incident' })
          assert_response 200
          assert child_tkt.reload.major_tickets_association.present?
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should not spam child INC for parent SR' do
          major_tkt = create_ticket(ticket_type: 'Service Request')
          child_tkt = create_ticket
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          major_tkt.update(spam: true)
          put :spam, construct_params({id: major_tkt.display_id, version: 'private', "isExcludeChildIncidents": true})
          assert_response 204
          assert Helpdesk::Ticket.find_by(display_id: child_tkt.display_id).spam == false
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end
      end
    end

    describe 'Reopen scenarios - ' do
      context 'Ticket type Reopen Scenarios' do

        it 'should not reopen parent INC ticket when child SR is reopened' do
          major_tkt = create_ticket(status: 5)
          child_tkt = create_ticket(ticket_type: 'Service Request', status: 5)
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: child_tkt.display_id }, { status: 2 })
          assert_response 200
          assert major_tkt.reload.status != 2
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should not reopen parent INC ticket when child INC is reopened' do
          major_tkt = create_ticket(status: 5)
          child_tkt = create_ticket(status: 5)
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: child_tkt.display_id }, { status: 2 })
          assert_response 200
          assert major_tkt.reload.status != 2
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should reopen parent SR ticket when child INC is reopened' do
          major_tkt = create_ticket(ticket_type: 'Service Request', status: 5)
          child_tkt = create_ticket(status: 5)
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: child_tkt.display_id }, { status: 2 })
          assert_response 200
          assert major_tkt.reload.status == 2
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end

        it 'should reopen parent SR ticket when child SR is reopened' do
          major_tkt = create_ticket(ticket_type: 'Service Request', status: 5)
          child_tkt = create_ticket(ticket_type: 'Service Request', status: 5)
          assoicate_parent_child_tickets(major_tkt, child_tkt)
          put :update, construct_params({ id: child_tkt.display_id }, { status: 2 })
          assert_response 200
          assert major_tkt.reload.status == 2
        ensure
          major_tkt&.destroy
          child_tkt&.destroy
        end
      end
    end
  end

  it 'should save local workspace field when field with same name is archived in another workspace' do

    allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
    Workspace.primary_workspace

    # create fields mappings for both workspaces
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })

    # create workspace1
    ws1 = create_ws_with_ticket_field_mapping({ primary: false})
    # create local fields for ws1
    text_field_ws1 = create_custom_field('test_tkt_custom_text_field', 'text', { workspace_id: ws1.display_id })
    text_field_ws1.save

    # create workspace2
    ws2 = create_ws_with_ticket_field_mapping({ primary: false, display_id: 102 })
    # create local fields for ws2 and archive it
    text_field_ws2 = create_custom_field('test_tkt_custom_text_field', 'text', { workspace_id: ws2.display_id })
    text_field_ws2.state = Helpdesk::TicketField::FIELD_STATES[:archived]
    text_field_ws2.save

    # create a ticket for ws1
    tkt = create_ticket({ workspace_id: ws1.display_id , custom_field: { text_field_ws1.name => 'hello'} })
    assert_equal tkt.safe_send(text_field_ws1.name), 'hello'
  end

  it 'should get tickets and verify outgoing email failure field in index api response' do
    stub_private_api
    ticket = create_ticket
    ticket.header_info[:email_notification_failure] = true
    ticket.schema_less_ticket.save(validate: false)
    ticket_ids = []
    ticket_ids << ticket.id
    result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
    get :index, controller_params
    response.status.should eql 200
  ensure
    stub_public_api
  end

  context 'employee onboarding ticket api' do
    before do
      stub_public_api
      @account.reload
      @account.features.employee_onboarding.create
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @tmp_name = 'Test Template'
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: 'Child Template')
      @account.reload
      create_onboarding_form
      form = @account.employee_onboarding_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)

      @onboarding_data = [
        { 'label' => 'name', 'value' => 'testuser', 'name' => 'cf_name' },
        { 'label' => 'email', 'value' => '', 'name' => 'cf_email' },
        { 'label' => 'city', 'value' => 'coimbatore', 'name' => 'cf_city' },
        { 'label' => 'Department', 'name' => 'cf_department', 'text' => 'IT', 'type' => 501, 'value' => 6, 'datasource' => 6 }
      ]

      allow_any_instance_of(Account).to receive(:employee_onboarding_form).and_return(form)
      allow_any_instance_of(OnboardingRequest).to receive(:ticket).and_return(double('ticket', onboarding_data: double('onboarding_data', field_data: @onboarding_data)))
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket = create_ticket({ requester_id: @user.id, source: 13 })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:onboarding_data).and_return(onb_req.ticket.onboarding_data)
    end

    after do
      @account.features.employee_onboarding.destroy
    end

    it 'should get tickets with onboarding data with lookup field' do
      get :index, controller_params(include: 'onboarding_context')
      assert_response(200)
      result = parse_response(@response.body)
      expected_response_with_fields = {'cf_name' => 'testuser', 'cf_email' => '', 'cf_city' => 'coimbatore', 'cf_department' => 6}
      expected_response_with_lookup = {'cf_department' => {'id' => 6, 'name' => 'Operations', 'description' => 'Operations Team'}}
      assert_equal(expected_response_with_fields, result['tickets'][0]['onboarding_context']['fields'])
      assert_equal(expected_response_with_lookup, result['tickets'][0]['onboarding_context']['lookup_values'])
    end

    it 'should get tickets with onboarding data without lookup field' do
      @onboarding_data = @onboarding_data.reject { |data| data['name'] == 'cf_department' }
      @onboarding_data << { 'label' => 'custom lookup', 'name' => 'cf_custom_lookup', 'type' => 501, 'value' => 1, 'datasource' => 'bo_users_1' }
      allow_any_instance_of(OnboardingRequest).to receive(:ticket).and_return(double('ticket', onboarding_data: double('onboarding_data', field_data: @onboarding_data)))
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket = create_ticket({ requester_id: @user.id, source: 13 })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:onboarding_data).and_return(onb_req.ticket.onboarding_data)
      get :index, controller_params(include: 'onboarding_context')
      assert_response(200)
      result = parse_response(@response.body)
      expected_response_with_fields = {'cf_name' => 'testuser', 'cf_email' => '', 'cf_city' => 'coimbatore', 'cf_custom_lookup' => 1}
      assert_equal(expected_response_with_fields, result['tickets'][0]['onboarding_context']['fields'])
      assert_equal(result['tickets'][0]['onboarding_context']['lookup_values'], {})
    end
  end

  context 'employee offboarding ticket api' do
    before do
      stub_public_api
      @account.reload
      create_v2_fields_and_actors
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @tmp_name = 'Test Template'
      @parent_template = (off_parent_template or create_offboarding_template({ name: (@tmp_name) }, true))
      @template = create_offboarding_template(name: 'Child Template')
      @user = @requester.make_current
      build_form if @account.employee_offboarding_form.blank?
      @account.reload
      build_asset_form
      build_software_form
      @account.employee_offboarding_form.update_active(true)
      form = @account.employee_offboarding_form
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)

      @offboarding_data = [
        { 'label' => 'name', 'value' => 'testuser', 'name' => 'cf_name' },
        { 'label' => 'email', 'value' => '', 'name' => 'cf_email' },
        { 'label' => 'city', 'value' => 'coimbatore', 'name' => 'cf_city' },
        { 'label' => 'Department', 'name' => 'cf_department', 'text' => 'IT', 'type' => 501, 'value' => 6, 'datasource' => 6 }
      ]

      allow_any_instance_of(Account).to receive(:employee_offboarding_form).and_return(form)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:ticket).and_return( double('ticket', offboarding_data: double('offboarding_data', field_data: @offboarding_data)) )
      offb_req = @account.offboarding_requests.awaiting_information(@user).first
      offb_req.status = 3
      offb_req.ticket = create_ticket({ requester_id: @user.id, source: 18 })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:offboarding_data).and_return(offb_req.ticket.offboarding_data)
    end

    after do
      @account.features.offboarding.destroy
    end

    it 'should get tickets with offboarding data with lookup field' do
      get :index, controller_params(include: 'offboarding_context')
      assert_response(200)
      result = parse_response(@response.body)
      expected_response_with_fields = {'cf_name' => 'testuser', 'cf_email' => '', 'cf_city' => 'coimbatore', 'cf_department' => 6}
      expected_response_with_lookup = {'cf_department' => {'id' => 6, 'name' => 'Operations', 'description' => 'Operations Team'}}
      assert_equal(expected_response_with_fields, result['tickets'][0]['offboarding_context']['fields'])
      assert_equal(expected_response_with_lookup, result['tickets'][0]['offboarding_context']['lookup_values'])
    end

    it 'should get tickets with offboarding data without lookup field' do
      @offboarding_data = @offboarding_data.reject { |data| data['name'] == 'cf_department' }
      @offboarding_data << { 'label' => 'custom lookup', 'name' => 'cf_custom_lookup', 'type' => 501, 'value' => 1, 'datasource' => 'bo_users_1' }
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:ticket).and_return(double('ticket', offboarding_data: double('offboarding_data', field_data: @offboarding_data)))
      offb_req = @account.offboarding_requests.awaiting_information(@user).first
      offb_req.status = 3
      offb_req.ticket = create_ticket({ requester_id: @user.id, source: 18 })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:offboarding_data).and_return(offb_req.ticket.offboarding_data)
      get :index, controller_params(include: 'offboarding_context')
      assert_response(200)
      result = parse_response(@response.body)
      expected_response_with_fields = {'cf_name' => 'testuser', 'cf_email' => '', 'cf_city' => 'coimbatore', 'cf_custom_lookup' => 1}
      assert_equal(expected_response_with_fields, result['tickets'][0]['offboarding_context']['fields'])
      assert_equal(result['tickets'][0]['offboarding_context']['lookup_values'], {})
    end
  end

  it 'should get ticket and verify outgoing email failure fields in show api response' do
    stub_private_api
    ticket = create_ticket
    ticket.header_info[:email_notification_failure] = true
    ticket.schema_less_ticket.save(validate: false)
    get :show, controller_params({ id: ticket.display_id })
    record = parse_response(@response.body)['ticket']
    assert_equal true, record['email_failure']
    assert_equal true, record['email_notification_failure']
  ensure
    stub_public_api
  end

  context 'Ticket Summary' do
    it 'Should save ticket summary and render summary details in update action' do
      stub_private_api
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      test_tkt = create_ticket({status: 2})
      summary_content = 'Test ticket summary'
      put :update, construct_params({id: test_tkt.display_id, summary: summary_content})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)['ticket']
      expect(test_tkt.reload.summary).to eq(summary_content)
      expect(parsed_response['summary']).to eq(summary_content)
      expect(parsed_response['summary_meta']).to be_present
      expect(parsed_response['summary_meta']['created_at']).to eq(parsed_response['summary_meta']['updated_at'])
    end

    it 'Should update ticket summary and render summary details in update action' do
      stub_private_api
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      @agent.make_current
      test_tkt = nil
      Timecop.freeze(Time.zone.now - 1.day) do
        test_tkt = create_ticket({status: 2})
        test_tkt.update_ticket_attributes({summary: 'Test ticket summary'})
      end
      summary_content = 'Updated Test ticket summary'
      put :update, construct_params({id: test_tkt.display_id, summary: summary_content})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)['ticket']
      expect(test_tkt.reload.summary).to eq(summary_content)
      expect(parsed_response['summary']).to eq(summary_content)
      expect(parsed_response['summary_meta']).to be_present
      expect(parsed_response['summary_meta']['created_at']).not_to eq(parsed_response['summary_meta']['updated_at'])
    end

    it 'Should delete summary when updated summary is empty' do
      stub_private_api
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      @agent.make_current
      test_tkt = nil
      Timecop.freeze(Time.zone.now - 1.day) do
        test_tkt = create_ticket({status: 2})
        test_tkt.update_ticket_attributes({summary: 'Test ticket summary'})
      end
      summary_content = ''
      put :update, construct_params({id: test_tkt.display_id, summary: summary_content})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)['ticket']
      expect(test_tkt.reload.summary).to eq(summary_content)
      expect(parsed_response['summary']).to eq(summary_content)
    end

    it 'Should render summary details in show action' do
      stub_private_api
      allow(controller).to receive(:private_ember_show_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      test_tkt = create_ticket({status: 2})
      @agent.make_current
      summary_content = 'Test ticket summary'
      test_tkt.update_ticket_attributes({summary: summary_content})
      get :show, controller_params({id: test_tkt.display_id})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)['ticket']
      expect(test_tkt.reload.summary).to eq(summary_content)
      expect(parsed_response['summary']).to eq(summary_content)
      expect(parsed_response['summary_meta']).to be_present
      expect(parsed_response['summary_meta']['created_at']).to eq(parsed_response['summary_meta']['updated_at'])
    end

  end

  context 'Ticket Error Scenarios' do
    it 'Should rollback the ticket update, when there is an exception during update' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      expect(controller).to receive(:construct_closure_rules_error).and_return('invalid_closure_rules')
      test_tkt = create_ticket({status: 2})
      initial_updated_at_time = test_tkt.updated_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_raise(StandardError.new('error_message'))
      put :update, construct_params({id: test_tkt.display_id, status: 3})
      expect(response.status).to eq(400)
      expect(test_tkt.reload.updated_at).to eq(initial_updated_at_time)
      expect(test_tkt.reload.status).to eq(2)
      expect(JSON.parse(response.body)['errors'].include?({ 'field' => 'closure_rules', 'message' => 'invalid_closure_rules', 'code' => 'invalid_value' })).to be_truthy
    ensure
      stub_public_api
    end

    it 'should rollback the ticket_update and not construct closure rules error' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow(controller).to receive(:ember_source?).and_return(true)
      expect(controller).not_to receive(:construct_closure_rules_error)
      test_tkt = create_ticket({status: 2})
      initial_updated_at_time = test_tkt.updated_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_raise(StandardError.new('error_message'))
      put :update, construct_params({id: test_tkt.display_id, status: 3})
      expect(response.status).to eq(400)
      expect(test_tkt.reload.updated_at).to eq(initial_updated_at_time)
      expect(test_tkt.reload.status).to eq(2)
      expect(JSON.parse(response.body)['errors'].exclude?({ 'field' => 'closure_rules', 'message' => 'invalid_closure_rules', 'code' => 'invalid_value' })).to be_truthy
    ensure
      stub_public_api
    end
  end

  describe '#show'  do
    before do
      stub_private_api
    end

    after { stub_public_api }

    let(:ticket) { create_ticket }

    it 'renders ticket details without post_incident_report_id' do
      get :show, controller_params(id: ticket.display_id)
      expect(response).to have_http_status(:ok)
      expect(parsed_response['ticket'].key?('post_incident_report_id')).to be_falsey
    end

    it 'test_ticket_details_api_when_Agent_only_having_requester_access_for_the_ticket' do
      allow(controller).to receive(:ember_or_native_mobile_show?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:restricted_in_helpdesk?).and_return(true)
      get :show, controller_params(id: ticket.display_id)
      expect(response.status).to eq(403)
      result = JSON.parse(response.body)
      assert result['code'] == 'access_denied'
      assert result['redirect_location'] == 'ticket_support_portal'
    end

    it 'test_ticket_details_api_when_user_not_valid' do
      allow(controller).to receive(:ember_or_native_mobile_show?).and_return(true)
      allow(controller).to receive(:api_current_user).and_return(nil)
      get :show, controller_params(id: ticket.display_id)
      expect(response.status).to eq(401)
    end

    it 'should return primary email when ticket is created with secondary but it gets deleted' do
      tkt = ticket
      primary_email = Faker::Internet.email
      secondary_email = Faker::Internet.email
      @requester = add_new_user(@account, email: primary_email)
      @requester.user_emails.new(email: secondary_email).save!
      tkt.requester_id = @requester.id
      tkt.sender_email = secondary_email
      tkt.save!
      expect(tkt.from_email).to eq(secondary_email)
      @requester.user_emails.last.destroy!
      @requester.user_emails.reload
      get :show, controller_params(id: tkt.display_id)
      res = JSON.parse(response.body)
      expect(res['ticket']['from_email']).to eq(primary_email)
      expect(response.status).to eq(200)
    end

    context 'ITAM powered from Device42 flag is enabled' do
      before_all do
        Account.current.enable_itam_powered_from_device42!
      end

      it 'should get associated cis and services ids for ticket' do
        ticket.cmdb_requests.create!(
          Itam::Cmdb::Request::ITEM_TYPE.values.map do |item_type|
            { item_id: Faker::Number.number(digits: 5), item_type: item_type }
          end
        )
        get :show, controller_params(id: ticket.display_id)
        expect(response).to have_http_status(:ok)
        res = JSON.parse(response.body)
        res['ticket']['associated_cis_and_services_ids'].each do |item_type, item_ids|
          expect(Itam::Cmdb::Request::ITEM_TYPE.keys).to include(item_type.to_sym)
          expect(item_ids.count).to eq(1)
        end
      end

      it 'should get associated cis and services ids for loaner service requests' do
        loaner_sr = get_ticket(create_service_request)
        loaner_sr.requested_catalog_items.first.cmdb_requests.create!(item_id: Faker::Number.number(digits: 4), item_type: Itam::Cmdb::Request::ITEM_TYPE.values.sample)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
        get :show, controller_params(id: loaner_sr.display_id)
        expect(response).to have_http_status(:ok)
        res = JSON.parse(response.body)
        res['ticket']['associated_cis_and_services_ids'].each do |item_type, item_ids|
          expect(Itam::Cmdb::Request::ITEM_TYPE.keys).to include(item_type.to_sym)
          expect(item_ids.count).to eq(1)
        end
      end
    end
  end

  context 'Ticket ITIL Association' do
    before(:each) do
      stub_public_api
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    end

    context 'itil_multi_associations' do

      it 'test_create_ticket_with_problem_display_id' do
        problem = create_problem
        params = ticket_params_hash.merge(problem: {'display_id': problem.display_id} )
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        problem.reload
        assert_equal result['ticket']['problem'], ticket_problem_pattern(problem).as_json
      end

      it 'test_link_problem_with_incorrect_display_id' do
        params = ticket_params_hash.merge(problem: {'display_id': 16738})
        post :create, construct_params({}, params)
        assert_response 400
        result = JSON.parse(@response.body)
        assert_equal result['description'], 'Validation failed'
      end

      it 'test_create_ticket_with_invalid_change_initiating_ticket' do
        params = ticket_params_hash.merge(change_initiating_ticket: {'display_id': 1672338})
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_invalid_change_initiated_by_ticket' do
        params = ticket_params_hash.merge(change_initiated_by_ticket: {'display_id': 1672338})
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_change_initiating_ticket' do
        change = create_change
        params = ticket_params_hash.merge(change_initiating_ticket: {'display_id': change.display_id})
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        assert_equal result['ticket']['change_initiating_ticket'], ticket_change_pattern(change).as_json
      end

      it 'test_create_ticket_with_change_initiated_by_ticket' do
        change_cause = create_change
        params = ticket_params_hash.merge(change_initiated_by_ticket: {'display_id': change_cause.display_id})
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        assert_equal result['ticket']['change_initiated_by_ticket'], ticket_change_pattern(change_cause).as_json
      end

      it 'test_update_ticket_with_problem_and_change_associations' do
        change = create_change
        change_cause = create_change
        problem = create_problem
        test_ticket = create_ticket
        params = {change_initiated_by_ticket: {'display_id': change.display_id}, change_initiating_ticket: {'display_id': change_cause.display_id}, problem: {'display_id': problem.display_id}}
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        problem.reload
        result = parse_response(@response.body)
        assert_equal result['ticket']['problem'], ticket_problem_pattern(problem).as_json
        assert_equal result['ticket']['change_initiating_ticket'], ticket_change_pattern(change_cause).as_json
        assert_equal result['ticket']['change_initiated_by_ticket'], ticket_change_pattern(change).as_json
      end

      it 'should not associate a problem if same problem is already associated with ticket and update other attributes to ticket' do
        problem = create_problem
        test_ticket = create_ticket
        link_problem(test_ticket, problem)
        params = { problem: { display_id: problem.display_id }, cc_emails: ['test1@gmail.com']}
        expect(controller).not_to receive(:dissociate_existing_problem)
        expect(Itil::MultiAssociationService).not_to receive(:call)
        put :update, construct_params( { id: test_ticket.display_id }, params )
        assert_response 200
        expect(JSON.parse(response.body)['ticket']['cc_emails'][0]).to eq('test1@gmail.com')
      end

      it 'should disassociate existing problems and update the new problem' do
        problem1 = create_problem
        problem2 = create_problem
        test_ticket = create_ticket
        link_problem(test_ticket, problem1)
        params = { problem: { display_id: problem2.display_id }}
        expect(controller).to receive(:dissociate_existing_problem).and_call_original
        expect(Itil::MultiAssociationService).to receive(:call).exactly(2).times.and_call_original
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        expect(JSON.parse(response.body)['ticket']['problem']['display_id']).to eq(problem2.display_id)
      end

      it 'should not update ticket if required custom field values not provided' do
        ticket = create_ticket
        create_dropdown_field({ field_alias: "custom_ticket_dropdown_#{@account.id}", choices: ['choice1&amp;choice2'] })
        ms_field = create_multiselect_dropdown_field(['Won&amp;done'])
        ms_field.required = true
        ms_field.save
        params = { cc_emails: ['test2@gmail.com'], custom_fields: {} }
        put :update, construct_params({ id: ticket.display_id }, params)
        assert_response 400
        resp = JSON.parse(response.body)
        expect(resp['errors'][0]['message']).to eq("It should be one of these values: 'choice1&choice2'")
        expect(resp['errors'][1]['message']).to eq("It should be one of these values: 'Won&done'")
      end

      it 'should not updated ticket and throw error without unescape html for multi select dropdown field is cache is not updated' do
        ticket = create_ticket
        ms_field = create_multiselect_dropdown_field(['Won&amp;done'])
        ms_field.required = true
        ms_field.save
        params = { cc_emails: ['test2@gmail.com'], custom_fields: {} }
        allow_any_instance_of(Account).to receive(:ticket_multi_select_fields_from_cache).and_return({})
        put :update, construct_params({ id: ticket.display_id }, params)
        assert_response 400
        resp = JSON.parse(response.body)
        expect(resp['errors'][0]['message']).to eq("It should be one of these values: '#{ms_field.picklist_values.first.display_id}'")
      end

      it 'test_update_associate_same_change_for_change_and_change_cause' do
        change = create_change
        test_ticket = create_ticket
        params = {change_initiated_by_ticket: {'display_id': change.display_id}, change_initiating_ticket: {'display_id': change.display_id}}
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 400
      end

      it 'test_ticket_with_associated_change' do
        change = create_change
        change_cause = create_change
        test_ticket = create_ticket
        map_itil_records(test_ticket, change_cause.id, :change_cause, :link)
        map_itil_records(test_ticket, change.id, :change, :link)
        test_ticket.reload
        get :show, controller_params(id: test_ticket.display_id, include: 'change')
        result = parse_response(@response.body)
        assert_equal result['ticket']['change_initiating_ticket'], ticket_change_pattern(change_cause).as_json
        assert_equal result['ticket']['change_initiated_by_ticket'], ticket_change_pattern(change).as_json
      end

      it 'should throw validation failed error if include argument is of type array' do
        test_ticket = create_ticket
        get :show, controller_params(id: test_ticket.display_id, include: ['change'])
        assert_response 400
        expect(JSON.parse(response.body)['errors'][0]['message']).to eq('The value provided is of type Array.It should be of type String')
      end

      # journey_data tests moved to tickets_controller_journey_data_spec.rb

      it 'test_create_ticket_with_changes_initiating_ticket' do
        change_cause = create_change
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': [ change_cause.display_id ]})
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        expect(result['ticket']['changes_initiating_ticket']).to be_present
      end

      it 'test_create_ticket_with_invalid_changes_initiating_ticket' do
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': 1672338})
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_more_than_30_ids_changes_initiating_ticket' do
        change_display_ids = []
        31.times do
          change = create_change
          display_id = change.display_id
          change_display_ids << display_id
        end
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': change_display_ids })
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_changes_initiated_by_ticket' do
        change = create_change
        params = ticket_params_hash.merge(changes_initiated_by_ticket: {'display_id': [ change.display_id ]})
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        assert_equal result['ticket']['changes_initiated_by_ticket'], [ticket_change_pattern(change).as_json]
      end

      it 'test_create_ticket_with_invalid_changes_initiated_by_ticket' do
        params = ticket_params_hash.merge(changes_initiated_by_ticket: {'display_id': 1672338})
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_more_than_30_ids_changes_initiated_by_ticket' do
        change_display_ids = []
        31.times do
          change = create_change
          display_id = change.display_id
          change_display_ids << display_id
        end
        params = ticket_params_hash.merge(changes_initiated_by_ticket: {'display_id': change_display_ids })
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_update_ticket_with_common_changes_and_change_causes_ids' do
        change = create_change
        test_ticket = create_ticket
        params = {changes_initiated_by_ticket: {'display_id': [change.display_id]}, changes_initiating_ticket: {'display_id': [change.display_id]}}
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 400
      end

      it 'test_update_ticket_with_problem_and_change_association' do
        change = create_change
        change_cause = create_change
        problem = create_problem
        test_ticket = create_ticket
        params = {change_initiated_by_ticket: {'display_id': change.display_id}, change_initiating_ticket: {'display_id': change_cause.display_id}, problem: {'display_id': problem.display_id}}
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        problem.reload
        result = parse_response(@response.body)
        assert_equal result['ticket']['problem'], ticket_problem_pattern(problem).as_json
        assert_equal result['ticket']['change_initiating_ticket'], ticket_change_pattern(change_cause).as_json
        assert_equal result['ticket']['change_initiated_by_ticket'], ticket_change_pattern(change).as_json
      end

      it 'test_update_ticket_with_problem_and_multi_association_changes_keys' do
        change = create_change
        change_cause = create_change
        problem = create_problem
        test_ticket = create_ticket
        params = {changes_initiated_by_ticket: {'display_id': [change.display_id]}, changes_initiating_ticket: {'display_id': [change_cause.display_id]}, problem: {'display_id': problem.display_id}}
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        result = parse_response(@response.body)
        expect(result['ticket']['problem']).to be_present
        expect(result['ticket']['changes_initiating_ticket']).to be_present
        expect(result['ticket']['changes_initiated_by_ticket']).to be_present
      end

      it 'test_create_ticket_with_changes_initiated_by_ticket' do
        change1 = create_change
        change2 = create_change
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': [ change1.display_id , change2.display_id ]})
        post :create, construct_params({}, params)
        assert_response 201
        result = parse_response(@response.body)
        expect(result['ticket']['changes_initiating_ticket']).to be_present
      end

      it 'test_create_ticket_with_invalid_changes_inititated_by_ticket' do
        change = create_change
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': change.display_id })
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_create_ticket_with_more_than_30_ids_changes_initiated_by_ticket' do
        change_display_ids = []
        31.times do
          change = create_change
          display_id = change.display_id
          change_display_ids << display_id
        end
        params = ticket_params_hash.merge(changes_initiating_ticket: {'display_id': change_display_ids })
        post :create, construct_params({}, params)
        assert_response 400
      end

      it 'test_update_ticket_with_common_changes_ids' do
        change = create_change
        change_cause = create_change
        test_ticket = create_ticket
        params = { changes_initiated_by_ticket: {'display_id': [change.display_id]}, changes_initiating_ticket: {'display_id': [change_cause.display_id]} }
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        result = parse_response(@response.body)
        expect(result['ticket']['changes_initiating_ticket']).to be_present
        expect(result['ticket']['changes_initiated_by_ticket']).to be_present
      end

      it 'test_update_ticket_with_problem_and_changes_associations' do
        change = create_change
        change_cause = create_change
        test_ticket = create_ticket
        params = { changes_initiated_by_ticket: {'display_id': [change.display_id]}, changes_initiating_ticket: {'display_id': [change_cause.display_id]} }
        put :update, construct_params( { id: test_ticket.display_id}, params )
        assert_response 200
        result = parse_response(@response.body)
        expect(result['ticket']['changes_initiating_ticket']).to be_present
        expect(result['ticket']['changes_initiated_by_ticket']).to be_present
      end

      it 'test_ticket_with_associated_changes' do
        change = create_change
        change_cause = create_change
        test_ticket = create_ticket
        map_itil_records(test_ticket, change_cause.id, :change_cause, :link)
        map_itil_records(test_ticket, change.id, :change, :link)
        test_ticket.reload
        get :show, controller_params(id: test_ticket.display_id, include: 'changes')
        result = parse_response(@response.body)
        expect(result['ticket']['changes_initiating_ticket']).to be_present
        expect(result['ticket']['changes_initiated_by_ticket']).to be_present
      end
    end

    context 'Validating Model Changes when Multi Association Flag is enabled' do

      it 'validate_model_changes_when_changes_are_associated_with_ticket' do
        Sidekiq::Worker.clear_all
        change = create_change
        test_ticket = create_ticket
        Sidekiq::Testing.fake! do
          map_itil_records(test_ticket, change.id, :change, :link)
        end
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_ticket_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'ticket_update' }
        v2_change_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'change_update' }
        v2_ticket_update_model_changes = v2_ticket_update_params[0]['args'][0]['params']['central_changes']['model_changes']
        v2_change_update_model_changes = v2_change_update_params[0]['args'][0]['params']['central_changes']['model_changes']
        association_action = :attached
        v2_ticket_update_model_changes = (v2_ticket_update_model_changes.to_json)
        v2_change_update_model_changes = (v2_change_update_model_changes.to_json)
        expected_ticket_update_model_changes = (ticket_itil_association_model_changes(association_action , change).to_json)
        expected_change_update_model_changes = (change_itil_association_model_changes(association_action  , test_ticket).to_json)
        expect(JsonCompare.get_diff(JSON.parse(v2_ticket_update_model_changes), JSON.parse(expected_ticket_update_model_changes))).to eq({})
        expect(JsonCompare.get_diff( JSON.parse(v2_change_update_model_changes) , JSON.parse(expected_change_update_model_changes))).to eq({})
      end

      it 'validate_model_changes_when_changes_are_dissociated_with_ticket' do
        Sidekiq::Worker.clear_all
        change = create_change
        test_ticket = create_ticket
        Sidekiq::Testing.fake! do
          map_itil_records(test_ticket, change.id, :change, :link)
          map_itil_records(test_ticket , change.id, :change , :unlink)
        end
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_ticket_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'ticket_update' }
        v2_change_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'change_update' }
        v2_ticket_update_model_changes = v2_ticket_update_params[1]['args'][0]['params']['central_changes']['model_changes']
        v2_change_update_model_changes = v2_change_update_params[1]['args'][0]['params']['central_changes']['model_changes']
        association_action = :detached
        v2_ticket_update_model_changes = (v2_ticket_update_model_changes.to_json)
        v2_change_update_model_changes = (v2_change_update_model_changes.to_json)
        expected_ticket_update_model_changes = (ticket_itil_association_model_changes(association_action , change).to_json)
        expected_change_update_model_changes = (change_itil_association_model_changes(association_action  , test_ticket).to_json)
        expect(JsonCompare.get_diff(JSON.parse(v2_ticket_update_model_changes), JSON.parse(expected_ticket_update_model_changes))).to eq({})
        expect(JsonCompare.get_diff( JSON.parse(v2_change_update_model_changes) , JSON.parse(expected_change_update_model_changes))).to eq({})
      end

      it 'validate_model_changes_when_problem_is_associated_with_ticket' do
        Sidekiq::Worker.clear_all
        problem = create_problem
        test_ticket = create_ticket
        problem_updated_at = Time.zone.parse(problem.updated_at.to_s).strftime('%Y-%m-%dT%H:%M:%S%:z')
        Sidekiq::Testing.fake! do
          map_itil_records(test_ticket, problem.id, :problem, :link)
        end
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_ticket_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'ticket_update' }
        v2_problem_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'problem_update' }
        v2_ticket_update_model_changes = v2_ticket_update_params[0]['args'][0]['params']['central_changes']['model_changes']
        v2_problem_update_model_changes = v2_problem_update_params[0]['args'][0]['params']['central_changes']['model_changes']
        association_action = :attached
        v2_ticket_update_model_changes = v2_ticket_update_model_changes.to_json
        v2_problem_update_model_changes = v2_problem_update_model_changes.to_json
        expected_ticket_update_model_changes = ticket_itil_association_model_changes(association_action, problem).to_json
        expected_problem_update_model_changes = problem_itil_association_model_changes(association_action, test_ticket).to_json
        problem_updated_at_after_association = Time.zone.parse(problem.reload.updated_at.to_s).strftime('%Y-%m-%dT%H:%M:%S%:z')
        expect(JsonCompare.get_diff(JSON.parse(v2_ticket_update_model_changes), JSON.parse(expected_ticket_update_model_changes))).to eq({})
      end

      it 'validate_model_changes_when_problem_is_dissociated_with_ticket' do
        Sidekiq::Worker.clear_all
        problem = create_problem
        test_ticket = create_ticket
        Sidekiq::Testing.fake! do
          map_itil_records(test_ticket, problem.id, :problem, :link)
          map_itil_records(test_ticket, problem.id, :problem, :unlink)
        end
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_ticket_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'ticket_update' }
        v2_problem_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'problem_update' }
        v2_ticket_update_model_changes = v2_ticket_update_params[1]['args'][0]['params']['central_changes']['model_changes']
        v2_problem_update_model_changes = v2_problem_update_params[1]['args'][0]['params']['central_changes']['model_changes']
        association_action = :detached
        v2_ticket_update_model_changes = v2_ticket_update_model_changes.to_json
        v2_problem_update_model_changes = v2_problem_update_model_changes.to_json
        expected_ticket_update_model_changes = ticket_itil_association_model_changes(association_action, problem).to_json
        expected_problem_update_model_changes = problem_itil_association_model_changes(association_action, test_ticket).to_json
        expect(JsonCompare.get_diff(JSON.parse(v2_ticket_update_model_changes), JSON.parse(expected_ticket_update_model_changes))).to eq({})
        expect(JsonCompare.get_diff( JSON.parse(v2_problem_update_model_changes) , JSON.parse(expected_problem_update_model_changes))).to eq({})
      end
    end
  end

  def ticket_itil_association_model_changes(type, item)
    mapping_secondary_type = item.class.name.eql?('Itil::Problem') ? 'problem' : 'change'
    item_details = { type: item.class.name, mapping_type: "ticket_#{mapping_secondary_type}" }
    {
     "#{type}_association" => [
      item_details.merge(id: item.display_id, name: item.subject)
    ],
    "#{type}": item_details.merge(display_id: item.display_id , id: item.id, name: item.subject)
    }
  end

  def change_itil_association_model_changes(type , ticket)
    item_details = {type: 'associated_ticket'  , mapping_type: 'ticket_change'}
    {
      "#{type}": item_details.merge( subject: ticket.subject , display_id: ticket.display_id, id: ticket.id )
    }
  end

  def problem_itil_association_model_changes(type , ticket)
    item_details = {type: 'associated_ticket'  , mapping_type: 'ticket_problem'}
    {
      "#{type}": item_details.merge( subject: ticket.subject , display_id: ticket.display_id, id: ticket.id )
    }
  end

  describe '#associated Services' do

    let(:test_tkt) { create_ticket({ ticket_type: TicketConstants::INCIDENT }) }
    let(:serv) { create_config_item({ ci_type_id: @account.ci_types.services.id }) }

    it 'should associate service on manual addition' do
      stub_const('Ticket::ApiTicketConstants::TICKET_IMPACTED_SERVICES_LIMIT', 5)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Ticket::TicketFilterValidation).to receive(:allowed_assets).and_return(@account.config_items.services.where(id: serv.id))
      stub_private_api
      put :associate_impacted_services, construct_params({ id: test_tkt.display_id }, { item_ids: [serv.display_id] })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['associated_impacted_services'][0]['service']['id']).to be(serv.id)
    end

    it 'should not associate impacted_services when agent doesnt have edit_ticket_properties' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: {"tickets_scope": '2'}})
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      test_ticket = create_ticket
      put :associate_impacted_services, construct_params({ id: test_ticket.display_id }, { item_ids: [serv.display_id] })
      assert_response 403
    end

    it 'should not associate impacted_services when agent doesnt have edit_ticket_properties' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets edit_ticket_properties), modules_scope: {"tickets_scope": '2'}})
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      test_ticket = create_ticket
      put :associate_impacted_services, construct_params({ id: test_ticket.display_id }, { item_ids: [serv.display_id] })
      assert_response 200
      expect(JSON.parse(response.body)['associated_impacted_services'][0]['service']['id']).to be(serv.id)
    end

    it 'should return bad request on attaching services more than limit' do
      stub_const('Ticket::ApiTicketConstants::TICKET_IMPACTED_SERVICES_LIMIT', 5)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Ticket::TicketFilterValidation).to receive(:allowed_assets).and_return(@account.config_items.services.where(id: serv.id))
      create_config_item_list(5, {ci_type_id: @account.ci_types.services }).map .map { |service| test_tkt.cmdb_impacted_services.create!(item_id: service.id) }
      stub_private_api
      put :associate_impacted_services, construct_params({ id: test_tkt.display_id }, { item_ids: [serv.display_id] })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['errors'][0]['field']).to eql('item_ids')
      expect(result['errors'][0]['code']).to eql('impacted_services_limit_exceeded')
    end
  end

  context 'Deatch problem' do

    before_all do
      @test_problem = create_problem({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
    end

    it 'when ticket type is updated to Service Request' do
      begin
        test_ticket = create_ticket
        map_itil_records(test_ticket, @test_problem.id, :problem, :link)
        params_hash = update_ticket_params_hash('Service Request')
        put :update, construct_params({id: test_ticket.display_id}, params_hash)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        test_ticket.reload.itil_ticket.problem_id.should be_nil
      ensure
        test_ticket.destroy
      end
    end

    it 'when multi-association is enabled and ticket type is updated to Service Request' do
      begin
        allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
        test_ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
        link_problem(test_ticket, @test_problem)
        params_hash = update_ticket_params_hash('Service Request')
        put :update, construct_params({id: test_ticket.display_id}, params_hash)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        test_ticket.reload.problems_attribute_for_getter.should be_nil
      ensure
        test_ticket.destroy
      end
    end

    it 'when ticket is soft deleted' do
      begin
        allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
        test_ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
        link_problem(test_ticket, @test_problem)
        put :destroy, construct_params({id: test_ticket.display_id})
        expect(response).to have_http_status(204)
        expect(test_ticket.reload.deleted).to be(true)
        test_ticket.problems_attribute_for_getter.should be_nil
      end
    end
  end

  context 'when ticket type is updated to Incident' do
    before_all do
      @service_category = create_service_category
    end

    it 'should not detach fulfilled assets' do
      begin
        hardware_ci_type = Cmdb::CiType.hardware
        hardware_service_item = create_service_item(@service_category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent], ci_type_id: hardware_ci_type.id})
        ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
        requested_item = create_catalog_requested_item(ticket.id, hardware_service_item.id, 1, quantity: 1)
        ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: hardware_ci_type.id)
        requested_item.fulfilled_items.create({item_id: ci.id, requestable_type: 'Helpdesk::Ticket', requestable_id: ticket.id})

        put :update, construct_params({id: ticket.display_id}, update_ticket_params_hash)

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(ticket.reload.config_items.count).to be_eql(1)
      ensure
        ticket.destroy
        hardware_service_item.destroy
        ci.destroy
      end
    end
  end

  context '#Search Enqueue' do
    before_all do
      Sidekiq::Worker.clear_all
      @primary_ws = Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
      @primary_ws.make_current
      @section_field = create_section_field
      @field_choices = @section_field.picklist_values.map(&:value)
      @checkbox_field_gw = create_custom_field(Faker::Lorem.word, 'checkbox', { workspace_id:Workspace::GLOBAL_WORKSPACE_DISPLAY_ID} )
      @ms_tkt_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'})
      @ticket_drop_field = create_multiselect_dropdown_field([Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word])
      @gl_lookup_field = create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @primary_ws = Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
      @text_field_pws = create_custom_field_without_check(Faker::Lorem.word, 'paragraph', { workspace_id: @primary_ws.display_id })
      @dates_field_pws = create_custom_field(Faker::Lorem.word, 'date', { workspace_id: @primary_ws.display_id})
      @number_field_pws = create_custom_field(Faker::Lorem.word, 'number', { workspace_id: @primary_ws.display_id})
      @checkbox_field_pws = create_custom_field(Faker::Lorem.words(number: 2).join('_'), 'checkbox', { workspace_id:@primary_ws.display_id} )
      @decimal_field_pws = create_custom_field(Faker::Lorem.word, 'decimal', { workspace_id: @primary_ws.display_id})
      @checkbox_field_gw.save
      @text_field_pws.save
      @dates_field_pws.save
      @number_field_pws.save
      @checkbox_field_pws.save
      @decimal_field_pws.save
      @ws1 = create_ws_with_ticket_field_mapping({ primary: false })
      @ws1.ticket_fields.all_custom_fields.destroy_all
      @text_field_content_ws = Faker::Lorem.words(number: 20).join
      @text_field_ws = create_custom_field_without_check(Faker::Lorem.word, 'paragraph', { workspace_id: @ws1.display_id })
      @dates_field_ws = create_custom_field_without_check(Faker::Lorem.word, 'date', { workspace_id: @ws1.display_id })
      @number_field_ws = create_custom_field(Faker::Lorem.word, 'number', { workspace_id: @ws1.display_id })
      @checkbox_field_ws = create_custom_field_without_check(Faker::Lorem.words(number: 2).join('_'), 'checkbox', { workspace_id: @ws1.display_id })
      @decimal_field_ws = create_custom_field(Faker::Lorem.word, 'decimal', { workspace_id: @ws1.display_id })
      @text_field_ws.save
      @dates_field_ws.save
      @number_field_ws.save
      @checkbox_field_ws.save
      @decimal_field_ws.save
      @create_group = create_group_with_agents(@account, agent_list: [@agent.id])
    end

    before do
      @account.clear_account_features_cache
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
      Current::MajorIncident.mim_event!
      allow(CloudAdapter::Storage).to receive(:store)
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
      allow(CloudAdapter::Storage).to receive(:delete)
    end

    # below case has been added to verify payload attribute type to avoid  data type mismatch
    # search team will accept long/text for array/int attributes
    # search team will accept text for string
    # date with ActiveSupport::TimeWithZone
    # also we validate if any new attribute will be added  in ticket to_esv2_json, it should be added in search side.

  end

  context '#central payload verification for tags' do

    before_all do
      @tag_ticket = create_ticket
    end

    before(:each) do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:get_agent_notifiers).and_return(nil)
    end

    it 'should include tags added via automator in model changes' do
      scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'add_tag', value: 'supervisor-tag1'}, {name: 'add_tag', value: 'supervisor-tag2'}]} ))
      @tag_ticket = create_ticket
      params = { ids: [@tag_ticket.display_id], scenario_id: scn_automation.id }
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        put :execute_scenario, construct_params(params, params)
      end
      assert_response 204
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_response = v2_obj.safe_send(:build_payload, v2_params)
      model_changes = v2_response.dig(:payload, :changes, :model_changes)
      expect(model_changes).to eql(scenario_tag_update_model_changes('added', %w(supervisor-tag1 supervisor-tag2), scn_automation, @tag_ticket.reload))
    end

    it 'should include tags added via UI in model changes' do
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        put :update, construct_params({ id: @tag_ticket.display_id }, { tags: %w(tag1 tag2)} )
      end
      assert_response 200
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_response = v2_obj.safe_send(:build_payload, v2_params)
      model_changes = v2_response.dig(:payload, :changes, :model_changes)
      expect(model_changes).to eql(tag_update_model_changes('added', %w(tag1 tag2), @tag_ticket.reload))
    end

    it 'should include tags removed via UI in model changes' do
      @tag_ticket.tags << Account.current.tags.new(name: 'remove-tag')
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @tag_ticket.instance_variable_set(:@model_changes_data, nil)
        put :update, construct_params({ id: @tag_ticket.display_id }, { tags: [] } )
      end
      assert_response 200
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_response = v2_obj.safe_send(:build_payload, v2_params)
      model_changes = v2_response.dig(:payload, :changes, :model_changes)
      expect(model_changes).to eql(tag_update_model_changes('removed', %w(remove-tag), @tag_ticket.reload))
    end

    it 'should include ticket_tags key when auto refresh flag is enabled' do
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        put :update, construct_params({ id: @tag_ticket.display_id }, { tags: %w(ticket_tag)} )
      end
      assert_response 200
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_response = v2_obj.safe_send(:build_payload, v2_params)
      model_changes = v2_response.dig(:payload, :changes, :model_changes)
      expect(model_changes.key?(:ticket_tags)).to be(true)
      expect(model_changes).to eql(tag_update_model_changes('added', %w(ticket_tag), @tag_ticket.reload))
    end
  end

  describe '#validation of access to assets with view_ci privilege across workspaces when creating tickets' do
    before_all do
      @primary_workspace = Workspace.primary_workspace
      @secondary_workspace = create_workspaces({name: 'Test IT Workspace', template_type: 1 })
      agent_with_ci_role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets view_ci]))
      agent_without_ci_role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets]))
      @primary_and_secondary_workspaces_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_with_ci_role.id }] }, { workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_with_ci_role.id }] } ])
      @secondary_workspace_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_with_ci_role.id }] } ])
      @primary_workspace_agent_without_ci_role = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_without_ci_role.id }] } ])
      @primary_workspace.make_current
    end

    after(:all) do
      workspaces = [@secondary_workspace]
      workspaces.map { |workspace| workspace.tickets.map(&:destroy) }
      workspaces.map(&:destroy)
    end

    context 'when agent from workspace 2 tries to create ticket by associating asset from workspace 1' do
      it 'should not allow agent to create ticket since workspace 1 assets are not permissible' do
        primary_workspace_asset = create_config_item(ci_type_id: @account.ci_types.services.id, workspace_id: @primary_workspace.display_id)
        secondary_workspace_asset1 = create_config_item(ci_type_id: @account.ci_types.services.id, workspace_id: @secondary_workspace.display_id)
        secondary_workspace_asset2 = create_config_item(ci_type_id: @account.ci_types.services.id, workspace_id: @secondary_workspace.display_id)
        login_as(@secondary_workspace_agent)

        params = ticket_params_hash.merge(assets: [{ display_id: primary_workspace_asset.display_id }, { display_id: secondary_workspace_asset1.display_id }, { display_id: secondary_workspace_asset2.display_id }])

        post :create, construct_params({}, params)

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['errors'][0]['code']).to eql('invalid_value')
        expect(result['errors'][0]['field']).to eql('assets')
        expect(result['errors'][0]['message']).to eql("Either you do not have access to following assets or they do not exist: [#{primary_workspace_asset.display_id}]")
      end
    end

    context 'when agent belonging to workspace 1 & 2 tries to create ticket by associating asset from workspace 1' do
      it 'should successfully create ticket with assets associated' do
        primary_workspace_asset = create_config_item(ci_type_id: @account.ci_types.services.id, workspace_id: @primary_workspace.display_id)
        login_as(@primary_and_secondary_workspaces_agent)

        params = ticket_params_hash.merge(assets: [{ display_id: primary_workspace_asset.display_id }])

        post :create, construct_params({}, params)

        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when agent without view_ci privilege tries to create ticket by associating asset' do
      it 'should not allow agent to create ticket since asset association is not permissible' do
        primary_workspace_asset = create_config_item(ci_type_id: @account.ci_types.services.id, workspace_id: @primary_workspace.display_id)
        login_as(@primary_workspace_agent_without_ci_role)

        params = ticket_params_hash.merge(assets: [{ display_id: primary_workspace_asset.display_id }])

        post :create, construct_params({}, params)

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['errors'][0]['code']).to eql('invalid_value')
        expect(result['errors'][0]['field']).to eql('assets')
        expect(result['errors'][0]['message']).to eql("Either you do not have access to following assets or they do not exist: [#{primary_workspace_asset.display_id}]")
      end
    end
  end

  context 'Archived fields' do

    before_all do
      @global_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_workspace = Workspace.primary_workspace
      @global_archived_field = create_global_custom_field_dropdown('global_archived_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], false)
      @local_archived_field = create_custom_field_dropdown('local_archived_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], false, @primary_workspace.display_id)
      Helpdesk::TicketFieldWsMapping.create(position: 101, field_id: @global_archived_field.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      Helpdesk::TicketFieldWsMapping.create(position: 100, field_id: @global_archived_field.id, workspace_id: @primary_workspace.display_id)
      Helpdesk::TicketFieldWsMapping.create(position: 102, field_id: @local_archived_field.id, workspace_id: @primary_workspace.display_id)
    end

    before(:each) do
      stub_private_api
    end

  end

  describe '#save_onboarding_progress' do
    before(:each) do
      Config.destroy_nuo_progress!
      Config.clear_cache_for(:nuo_progress)
      stub_private_api
    end

    context 'when can_save_progress? returns false' do

      before(:each) do
        allow(controller).to receive(:can_save_progress?).and_return(false)
      end

      it 'should not save onboarding guide progress with ticket create' do
        post :create, construct_params({}, ticket_params_hash)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(Config.nuo_progress).to be_nil
      end

      it 'should not save onboarding guide progress with ticket resolve' do
        test_tkt = create_ticket
        test_tkt.reload
        put :update, construct_params({ id: test_tkt.display_id }, { status: 4 } )
        assert_response 200
        expect(Config.nuo_progress).to be_nil
      ensure
        test_tkt&.destroy
      end
    end

    context 'when can_save_progress? returns true' do

      before(:each) do
        allow(controller).to receive(:can_save_progress?).and_return(true)
      end

      it 'should save onboarding guide progress with ticket create' do
        post :create, construct_params({}, ticket_params_hash)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'create_ticket' => true})
      end

      it 'should save onboarding guide progress with quick action' do
        test_ticket = fetch_ticket
        put :quick_action, construct_params({id: test_ticket.display_id, value: 4, assign: 'status', include: 'stats', version: 'private'})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'resolve_ticket' => true})
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      let(:ticket) { create_ticket }

      before do
        allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
      end

      context 'when can_save_progress? returns false' do
        before do
          allow(controller).to receive(:can_save_progress?).and_return(false)
        end

        it 'should not save onboarding guide progress with ticket create' do
          post :create, construct_params({}, ticket_params_hash)
          expect(response).to have_http_status(:created)
          expect(Config.nuo_progress).to be_nil
        end

        it 'should not save onboarding guide progress with ticket update as resolved' do
          put :update, construct_params({ id: ticket.display_id, status: Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved') })
          expect(response).to have_http_status(:ok)
          expect(Config.nuo_progress).to be_nil
        end

        it 'should not save onboarding guide progress with ticket update as resolved' do
          put :close, construct_params({id: ticket.display_id})
          expect(response).to have_http_status(:no_content)
          expect(Config.nuo_progress).to be_nil
        end

        it 'should save onboarding guide progress with quick action' do
          put :quick_action, construct_params({id: ticket.display_id, value: Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), assign: 'status', include: 'stats', version: 'private'})
          expect(response).to have_http_status(:ok)
          expect(Config.nuo_progress).to be_nil
        end
      end

      context 'when can_save_progress? returns true' do
        it 'should save onboarding guide progress with ticket create' do
          post :create, construct_params({}, ticket_params_hash)
          expect(response).to have_http_status(:created)
          expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'create_ticket' => true})
        end

        it 'should save onboarding guide progress with ticket update as resolved' do
          put :update, construct_params({ id: ticket.display_id, status: Ticket::TicketField::TicketStatus::RESOLVED })
          expect(response).to have_http_status(:ok)
          expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'resolve_ticket' => true})
        end

        it 'should not save onboarding guide progress with ticket update as resolved' do
          put :close, construct_params({id: ticket.display_id})
          expect(response).to have_http_status(:no_content)
          expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'resolve_ticket' => true})
        end

        it 'should save onboarding guide progress with quick action' do
          put :quick_action, construct_params({id: ticket.display_id, value: Ticket::TicketField::TicketStatus::RESOLVED, assign: 'status', include: 'stats', version: 'private'})
          expect(response).to have_http_status(:ok)
          expect(Config.nuo_progress[:config]['recommended_features']['ticketing']).to include({'resolve_ticket' => true})
        end
      end
    end
  end

  describe '#closure_rules' do

    context 'archived_workspace_tasks' do

      before_all do
        Config.where(workspace_id: Workspace.primary_workspace.display_id, config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
        create_ticket_config({config: {ticket: {incident: {closed: ['check_ticket_incompleted_tasks'], resolved: []}, service_request: {closed: [], resolved: []}}}})
        @archived_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        @account.clear_workspaces_from_cache
      end

      before(:each) do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      end

    end
  end

  describe '#assign_protected' do
    let(:controller_object) { Ticket::TicketsController.new }

    it 'should build schema less ticket if ticket schema is nil and assign default source if source is 0' do
      ticket = create_ticket
      ticket.source = 0
      ticket.save(validate: false)
      controller_object.instance_variable_set('@item', ticket)
      allow(controller_object).to receive(:params).and_return({ 'ticket' => {} })
      expect(controller_object).to receive(:current_account).and_return(@account)
      expect(ticket).to receive(:schema_less_ticket).and_return(nil)
      expect(ticket.source).to eq(0)
      controller_object.send(:assign_protected)
      expect(ticket.source).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone])
    end
  end

  describe '#build_ticket_body_attributes' do
    let(:controller_object) { Ticket::TicketsController.new }

    it 'should build ticket body attributes' do
      allow(controller_object).to receive(:params).and_return({ 'ticket' => { description: 'dummy' } })
      result = controller_object.send(:build_ticket_body_attributes)
      expect(result).to eq({ 'ticket_body_attributes' => { 'description_html' => 'dummy' }})
    end
  end

  describe '#update ticket source to chatbot validation' do
    before(:each) do
      stub_private_api
    end
    it 'should create ticket and update source to chatbot' do
      params = {
        subject: 'Test ticket', description: 'This is a dummy description for testing', email: Faker::Internet.email, priority: 2, status: 2, type: 'Incident', source: 1 # Email source
      }
      post :create, construct_params({}, params)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      ticket_id = result['ticket']['id']
      expect(ticket_id).to be_present
      update_params = {source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:chatbot]}
      put :update, construct_params({ id: ticket_id }, update_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ticket = @account.tickets.find_by(display_id: ticket_id)
      expect(ticket.source).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:chatbot])
    end
  end

  context 'when account is in MSP mode', account_mode: :msp do
    let(:new_workspace) { create_client }
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:requester) { add_new_user(@account) }

    # MSP TODO: Need to incorporate this with the user factory
    before do
      new_workspace.workspace_users.create(user_id: requester.id)
      primary_workspace.make_current
    end

    context 'ESM Attachment List view' do
      # it 'should return attachment_list' do
      #   role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: { 'tickets_scope': '2' } })
      #   test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      #   login_as(test_agent)
      #   test_ticket = create_ticket({ ticket_type: 'Service Request' })
      #   helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: test_ticket.id, attachable_type: 'Helpdesk::Ticket' })
      #   get :attachment_list, params: construct_params({ id: test_ticket.display_id, attachable_type: helpdesk_attachment.attachable_type })[:params]
      #   parse_response = JSON.parse(response.body)
      #   expect(parse_response['attachments'].present?).to be_eql(true)
      # end

      context 'with storage_meta in document generator attachments' do
        let(:primary_workspace) { @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id).make_current }
        let!(:template) { build_doc_template(attachment: true, workspace_id: primary_workspace.display_id, storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_config: { 'storage_path' => 'Test/Path' }) }
        let!(:template_without_storage) { build_doc_template(attachment: true, workspace_id: primary_workspace.display_id) }
        let!(:catalog_item) { build_catalog_item(workspace_id: primary_workspace.display_id, template_id: template.id) }
        let!(:requested_item) do
          service_request = FactoryBot.build(:ticket)
          service_request.update!({
            ticket_type: TicketConstants::SERVICE_REQUEST,
            requester_id: User.first.id,
            display_id: nil,
            workspace_id: primary_workspace.display_id
          })
          service_request.reload
          req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
          req_item
        end

        before do
          role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: { 'tickets_scope': '2' } })
          test_agent = add_agent(@account, active: 1, role_ids: [role.id])
          login_as(test_agent)
        end

        it 'includes storage_meta when document has storage configuration' do
          actual_storage_path = Faker::Internet.url(scheme: 'https') + '/sites/Employee/Documents/Reports/Q4.pdf'
          @requested_document = build_requested_document(
            template_id: template.id,
            requested_item_id: requested_item.id,
            workspace_id: primary_workspace.id,
            user_id: User.first.id,
            attachment: true,
            status: Catalog::RequestedDocument.statuses[:default],
            storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
            storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success],
            meta: {
              'storage_meta' => {
                'actual_storage_path' => actual_storage_path
              }
            }
          )
          @requested_document.status = Catalog::RequestedDocument.statuses[:completed]
          @requested_document.save!
          @requested_document.storage_status = Catalog::RequestedDocument.storage_statuses[:upload_success]
          @requested_document.meta = {
            'storage_meta' => {
              'actual_storage_path' => actual_storage_path
            }
          }
          @requested_document.save!
          attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: requested_item.id, attachable_type: 'Helpdesk::Note' })
          requested_item.attachments << attachment
          requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
          requested_item.save!
          requested_item.reload
          allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(true)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:attachment_url_for_api).and_return(Faker::Internet.url(scheme: 'https'))
          allow_any_instance_of(Catalog::RequestedItem).to receive(:requested_document).and_return(@requested_document)
          allow_any_instance_of(Helpdesk::Attachment).to receive(:accessible?).and_return(true)

          get :attachment_list, params: construct_params({
            id: requested_item.service_request.display_id,
            attachable_type: ['Helpdesk::Note'],
            requested_item_ids: [requested_item.id]
          })[:params]
          parse_response = JSON.parse(response.body)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

          attachment_data = parse_response['attachments'].first
          expect(attachment_data['storage_meta']).to be_present
          expect(attachment_data['storage_meta']['storage_status']).to eq('upload_success')
          expect(attachment_data['storage_meta']['actual_storage_path']).to eq(actual_storage_path)
        end

        it 'includes storage_meta with error_code for upload_failed status' do
          @requested_document = build_requested_document(
            template_id: template.id,
            requested_item_id: requested_item.id,
            workspace_id: primary_workspace.id,
            user_id: User.first.id,
            attachment: true,
            status: Catalog::RequestedDocument.statuses[:default],
            storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
            storage_status: Catalog::RequestedDocument.storage_statuses[:upload_failed],
            meta: {
              'storage_meta' => {
                'error_code' => 'TIMEOUT_ERROR'
              }
            }
          )
          @requested_document.status = Catalog::RequestedDocument.statuses[:completed]
          @requested_document.save!
          @requested_document.storage_status = Catalog::RequestedDocument.storage_statuses[:upload_failed]
          @requested_document.meta = {
            'storage_meta' => {
              'error_code' => 'TIMEOUT_ERROR'
            }
          }
          @requested_document.save!
          attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: requested_item.id, attachable_type: 'Helpdesk::Note' })
          requested_item.attachments << attachment
          requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
          requested_item.save!
          requested_item.reload
          allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(true)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:requested_document).and_return(@requested_document)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:attachment_url_for_api).and_return(Faker::Internet.url(scheme: 'https'))
          allow_any_instance_of(Helpdesk::Attachment).to receive(:accessible?).and_return(true)
          get :attachment_list, params: construct_params({
            id: requested_item.service_request.display_id,
            attachable_type: ['Helpdesk::Note'],
            requested_item_ids: [requested_item.id]
          })[:params]

          parse_response = JSON.parse(response.body)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

          attachment_data = parse_response['attachments'].first
          expect(attachment_data['storage_meta']).to be_present
          expect(attachment_data['storage_meta']['storage_status']).to eq('upload_failed')
          expect(attachment_data['storage_meta']['error_code']).to eq('TIMEOUT_ERROR')
        end

        it 'does not include storage_meta when storage is not configured' do
          @requested_document = build_requested_document(
            template_id: template_without_storage.id,
            requested_item_id: requested_item.id,
            workspace_id: primary_workspace.id,
            user_id: User.first.id,
            attachment: true,
            status: Catalog::RequestedDocument.statuses[:default],
            storage_app_id: nil,
            storage_status: nil
          )
          @requested_document.status = Catalog::RequestedDocument.statuses[:completed]
          @requested_document.save!
          attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: requested_item.id, attachable_type: 'Helpdesk::Note' })
          requested_item.attachments << attachment
          requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
          requested_item.save!
          allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(true)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:requested_document).and_return(@requested_document)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:attachment_url_for_api).and_return(Faker::Internet.url(scheme: 'https'))
          allow_any_instance_of(Helpdesk::Attachment).to receive(:accessible?).and_return(true)
          get :attachment_list, params: construct_params({
            id: requested_item.service_request.display_id,
            attachable_type: ['Helpdesk::Note'],
            requested_item_ids: [requested_item.id]
          })[:params]

          parse_response = JSON.parse(response.body)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

          attachment_data = parse_response['attachments'].first
          expect(attachment_data).not_to have_key('storage_meta')
        end

        it 'does not include storage_meta when only storage_app_id is present' do
          @requested_document = build_requested_document(
            template_id: template.id,
            requested_item_id: requested_item.id,
            workspace_id: primary_workspace.id,
            user_id: User.first.id,
            attachment: true,
            status: Catalog::RequestedDocument.statuses[:default],
            storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
            storage_status: nil
          )
          @requested_document.status = Catalog::RequestedDocument.statuses[:completed]
          @requested_document.save!
          @requested_document.storage_status = nil
          @requested_document.meta = nil
          @requested_document.save!
          attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: requested_item.id, attachable_type: 'Helpdesk::Note' })
          requested_item.attachments << attachment
          requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
          requested_item.save!
          requested_item.reload
          allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(true)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:requested_document).and_return(@requested_document)
          allow_any_instance_of(Catalog::RequestedItem).to receive(:attachment_url_for_api).and_return(Faker::Internet.url(scheme: 'https'))
          allow_any_instance_of(Helpdesk::Attachment).to receive(:accessible?).and_return(true)
          get :attachment_list, params: construct_params({
            id: requested_item.service_request.display_id,
            attachable_type: ['Helpdesk::Note'],
            requested_item_ids: [requested_item.id]
          })[:params]

          parse_response = JSON.parse(response.body)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          attachment_data = parse_response['attachments'].first
          expect(attachment_data).not_to have_key('storage_meta')
        end
      end

      # Commenting the below case as SR is not applicable for MSP
      # it 'should evaluate service item' do
      #   Account.current.features.business_rules.create
      #   role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: { 'tickets_scope': '2' } })
      #   test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      #   login_as(test_agent)
      #   category = create_service_category
      #   item = create_service_item(category.id)
      #   service_request = create_service_request
      #   ticket = get_ticket(service_request)
      #   req_item = create_catalog_requested_item(ticket.id, item.id, 1)
      #   req_item_value = req_item.build_requested_item_value
      #   req_item_value.requested_item_id = req_item.id
      #   req_item_value.save!
      #   get :eval_sr_business_rule, params: construct_params({ id: ticket.display_id, requested_item_ids: req_item.id })[:params]
      #   parse_response = JSON.parse(response.body)
      #   expect(parse_response['requested_item_ids'].present?).to be_eql(true)
      # end

      # it 'should not evaluate br with Incident' do
      #   role = create_role( { name: Faker::Name.name, privilege_list: %w(view_ci manage_tickets), modules_scope: { 'tickets_scope': '2' } })
      #   test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      #   login_as(test_agent)
      #   category = create_service_category
      #   item = create_service_item(category.id)
      #   service_request = create_service_request
      #   ticket = get_ticket(service_request)
      #   req_item = create_catalog_requested_item(ticket.id, item.id, 1)
      #   req_item_value = req_item.build_requested_item_value
      #   req_item_value.requested_item_id = req_item.id
      #   req_item_value.save!
      #   ticket.update(ticket_type: 'Incident')
      #   ticket.reload
      #   get :eval_sr_business_rule, params: construct_params({ id: ticket.display_id, requested_item_ids: req_item.id })[:params]
      #   parse_response = JSON.parse(response.body)
      #   expect(parse_response['requested_item_ids'].present?).to be_eql(false)
      # end
    end

    describe '#move_ws' do
      let(:ticket) { create_ticket(workspace_id: primary_workspace.display_id) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:role) { create_role(privilege_list: %w[manage_tickets move_tickets]) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:agent) { add_agent(@account, { role: role.id, user_roles_attributes: agent_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
      let(:user_role_attributes) do
        [
          { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
        ]
      end
      let(:agent_role_attributes) do
        [
          { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
        ]
      end
      before do
        login_as(user)
      end

      context 'when unpermitted params are passed' do
        it 'returns 400' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, group_id: Faker::Number.number.to_i })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', :invalid_field)])
        end
      end

      context 'when permitted params are passed' do
        context 'when given workspace_id is invalid' do
          it 'returns 400' do
            put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: Faker::Lorem.word, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
          end
        end

        context 'when given requester_id is invalid' do
          it 'returns 400' do
            put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: Faker::Lorem.word })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
          end
        end

        context 'when given requester_id is missing' do
          it 'returns 400' do
            put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :blank)])
          end
        end
      end

      context 'when target workspace is primary workspace' do
        it 'returns 400' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: primary_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([
            bad_request_error_pattern('workspace_id', I18n.t('api_error_messages.move.invalid_target_client'))
          ])
        end
      end

      context 'when workspace is inactive' do
        let(:workspace) { create_workspaces({ state: Workspace::WORKSPACE_STATE[:inactive] }) }
        before do
          workspace.workspace_users.create(user_id: requester.id)
          primary_workspace.make_current
        end

        it 'returns 400' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', 'workspace is not active')])
        end
      end

      context 'when requester id is not found' do
        it 'returns 400' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: Faker::Number.number.to_i })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', I18n.t('flash.agents.user_not_mapped_to_workspace'))])
        end
      end

      context 'when ticket is not in primary workspace' do
        let(:ticket) { create_ticket(workspace_id: new_workspace.display_id) }
        let(:another_workspace) { create_workspaces }
        before do
          another_workspace.workspace_users.create(user_id: requester.id)
          new_workspace.make_current
        end

        it 'returns 400' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: another_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('api_error_messages.move.invalid_source_client'))])
        end
      end

      context 'when tickets with custom fields is moved' do
        before do
          field = create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], nil, primary_workspace.display_id)
          ticket.custom_field = { field.name => 'Get Smart' }
          ticket.save
        end

        it 'should nullify' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:ok)
          expect(ticket.reload.custom_field).to be_empty
        end
      end

      context 'when tickets with custom local lookup fields is moved' do
        before do
          req = add_new_user(@account, {workspace_id: primary_workspace.display_id})
          dept = create_department
          # Store values in ticket additional data
          ticket.ticket_additional_data[req_lookup_field.prefered_ff_col] = req.id
          ticket.ticket_additional_data[location_lookup_field.prefered_ff_col] = @account.cmdb_locations.first.id
          ticket.ticket_additional_data[department_lookup_field.prefered_ff_col] = dept.id
          ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col] = req.id
          ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col] = @agent.id
          ticket.ticket_additional_data.save
          ticket.ticket_additional_data.reload
        end

        let(:req_lookup_field) { create_lookup_field(primary_workspace.display_id, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters]) }
        let(:agent_lookup_field) { create_lookup_field(primary_workspace.display_id, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents]) }
        let(:location_lookup_field) { create_lookup_field(primary_workspace.display_id, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]) }
        let(:department_lookup_field) { create_lookup_field(primary_workspace.display_id, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments]) }
        let(:all_users_lookup_field) { create_lookup_field(primary_workspace.display_id, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]) }

        it 'should nullify' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:ok)
          ticket.ticket_additional_data.reload
          expect(ticket.ticket_additional_data[req_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[location_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[department_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col]).to be_nil
        end
      end

      context 'when tickets with custom global lookup fields is moved' do
        before do
          req = add_new_user(@account, {workspace_id: primary_workspace.display_id})
          dept = create_department
          # Store values in ticket additional data
          ticket.ticket_additional_data[req_lookup_field.prefered_ff_col] = req.id
          ticket.ticket_additional_data[location_lookup_field.prefered_ff_col] = @account.cmdb_locations.first.id
          ticket.ticket_additional_data[department_lookup_field.prefered_ff_col] = dept.id
          ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col] = req.id
          ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col] = @agent.id
          ticket.ticket_additional_data.save
          ticket.ticket_additional_data.reload
        end

        let(:req_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters]) }
        let(:agent_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents]) }
        let(:location_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]) }
        let(:department_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments]) }
        let(:all_users_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]) }

        it 'should nullify' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:ok)
          ticket.ticket_additional_data.reload
          expect(ticket.ticket_additional_data[req_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[location_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[department_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col]).to be_nil
          expect(ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col]).to be_eql(@agent.id)
        end
      end

      context 'when ticket is moved to new workspace with portal' do
        before do
          allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          client_portal = Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
          WorkspaceSharedSetting.create!({account: @account, workspace: new_workspace, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: client_portal.id, created_by: @account.users.last.email})
        end

        it 'should update the token' do
          prev_token = ticket.schema_less_ticket.string_tc01
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:ok)
          expect(ticket.reload.schema_less_ticket.string_tc01).not_to eq(prev_token)
        end
      end

      context 'when ticket is moved to new workspace without portal' do
        it 'should not update the token' do
          prev_token = ticket.schema_less_ticket.string_tc01
          put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
          expect(response).to have_http_status(:ok)
          expect(ticket.reload.schema_less_ticket.string_tc01).to eq(prev_token)
        end
      end

      context 'when given requester_id is part of the workspace as agent' do
        before do
          new_workspace.workspace_users.create(user_id: @agent.id)
        end

        # it 'updates the workspace' do
        #   put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: @agent.id })[:params]
        #   expect(response).to have_http_status(:ok)
        #   expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
        # end
      end

      context 'when given requester_id is part of the workspace as requester' do
        # it 'updates the workspace' do
        #   put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
        #   expect(response).to have_http_status(:ok)
        #   expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
        # end
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end
          let(:group_id) { group.id }

          context 'when requester_id is missing' do
            it 'returns 400' do
              put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, group_id: group.id, responder_id: agent.id })[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :blank)])
            end
          end

          context 'when group_id and responder_id are present' do
            it 'moves the ticket' do
              put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id, responder_id: agent.id })[:params]
              expect(response).to have_http_status(:ok)
              expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
              expect(ticket.group_id).to eq(group.id)
              expect(ticket.responder_id).to eq(agent.id)
            end

            context 'when agent is not part of the group' do
              let(:new_group) { create_group(@account, workspace_id: global_workspace_id) }
              let(:group_id) { new_group.id }

              it 'returns 400' do
                put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id, responder_id: agent.id })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id_and_group_id', I18n.t('itil.change.tasks.invalid_agent_group'))])
              end
            end
          end

          context 'when group_id and responder_id are not present' do
            it 'moves the ticket' do
              put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
              expect(response).to have_http_status(:ok)
              expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
              expect(ticket.group_id).to be_nil
              expect(ticket.responder_id).to be_nil
            end
          end

          context 'when only group_id is present' do
            it 'moves the ticket' do
              put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id })[:params]
              expect(response).to have_http_status(:ok)
              expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
              expect(ticket.group_id).to eq(group.id)
              expect(ticket.responder_id).to be_nil
            end

            context 'when group_id is invalid' do
              it 'returns 400' do
                put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: Faker::Number.number.to_i })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', I18n.t('cmdb.contract.invalid_group_id'))])
              end
            end

            context 'when group_id is in wrong format' do
              it 'returns 400' do
                put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: Faker::Lorem.word })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
              end
            end
          end

          context 'when only responder_id is present' do
            it 'moves the ticket' do
              put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
              expect(response).to have_http_status(:ok)
              expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
              expect(ticket.group_id).to be_nil
              expect(ticket.responder_id).to eq(agent.id)
            end

            context 'when responder_id is in wrong format' do
              it 'returns 400' do
                put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: Faker::Lorem.word })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
              end
            end
          end

          context 'when ticket is already assigned to an agent' do
            let(:ticket) { create_ticket(workspace_id: primary_workspace.display_id, responder_id: agent.id) }

            context 'when the assigned agent is part of the new client' do
              let(:agent_role_attributes) do
                [
                  { role_id: role.id, workspace_id: new_workspace.display_id, assignment_scope: scope }
                ]
              end
              let(:workspace_info) do
                [
                  {
                    workspace_id: new_workspace.display_id,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
                  }
                ]
              end
              it 'does not change the responder_id' do
                put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
                expect(response).to have_http_status(:ok)
                expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                expect(ticket.responder_id).to eq(agent.id)
              end
            end
          end

          context 'when ticket is already assigned to a group' do
            let(:ticket) { create_ticket({workspace_id: primary_workspace.display_id, responder_id: agent.id}, group) }

            context 'when ticket is already assigned to an agent' do
              context 'when the assigned agent is part of the new client' do
                let(:agent_role_attributes) do
                  [
                    { role_id: role.id, workspace_id: new_workspace.display_id, assignment_scope: scope }
                  ]
                end
                let(:workspace_info) do
                  [
                    {
                      workspace_id: new_workspace.display_id,
                      observer_of: [],
                      member_of: [],
                      roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
                    }
                  ]
                end

                it 'does not change the responder_id' do
                  put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                  expect(ticket.responder_id).to eq(agent.id)
                end
              end

              context 'when the assigned agent is not part of the group' do
                let(:new_group) { create_group(@account, workspace_id: global_workspace_id) }
                let(:group_id) { new_group.id }
                it 'nullifies the responder_id' do
                  put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                  expect(ticket.responder_id).to be_nil
                end
              end
            end
          end
        end

        context 'when user does not have access to the workspace' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: primary_workspace.display_id, assignment_scope: scope }
            ]
          end
          before do
            new_client.workspace_users.create(user_id: requester.id)
          end

          it 'returns 400' do
            put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_client.display_id, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('flash.agents.user_not_mapped_to_workspace'))])
          end
        end

        context 'when agent does not have access to the workspace' do
          let(:new_client) { create_client }
          let(:agent_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'returns 400' do
            put :move_ws, params: construct_params({ id: ticket.display_id }, { workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id', I18n.t('itil.change.tasks.invalid_agent'))])
          end
        end
      end
    end

    describe '#move_workspace' do
      let(:new_tickets) { tickets(3) }
      let(:ticket) { create_ticket(workspace_id: new_workspace.display_id) }
      let(:ticket_ids) { new_tickets.map(&:display_id) }
      let(:role) { create_role(privilege_list: %w[manage_tickets move_tickets]) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      let(:user_role_attributes) do
        [
          { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        ]
      end
      before do
        login_as(user)
      end

      context 'when unpermitted params are passed' do
        it 'returns 400' do
          put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, group_id: Faker::Number.number.to_i })[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', :invalid_field)])
        end
      end

      context 'when permitted params are passed' do
        context 'when given workspace_id is invalid' do
          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: Faker::Lorem.word, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
          end
        end

        context 'when given requester_id is invalid' do
          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: Faker::Lorem.word })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
          end
        end

        context 'when requester_id is missing' do
          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :blank)])
          end
        end

        context 'when target workspace is primary workspace' do
          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: primary_workspace.display_id, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([
              bad_request_error_pattern('workspace_id', I18n.t('api_error_messages.move.invalid_target_client'))
            ])
          end
        end

        context 'when workspace is inactive' do
          let(:workspace) { create_workspaces({ state: Workspace::WORKSPACE_STATE[:inactive] }) }
          before do
            workspace.workspace_users.create(user_id: requester.id)
            primary_workspace.make_current
          end

          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: workspace.display_id, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', 'workspace is not active')])
          end
        end

        context 'when requester id is not found' do
          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: Faker::Number.number.to_i })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', I18n.t('flash.agents.user_not_mapped_to_workspace'))])
          end
        end

        context 'when ticket is not in primary workspace' do
          let(:ticket) { create_ticket(workspace_id: new_workspace.display_id) }
          let(:another_workspace) { create_workspaces }
          before do
            another_workspace.workspace_users.create(user_id: requester.id)
            new_workspace.make_current
            test_role = @account.roles.find_by(name: 'IT Supervisor')
            ws_info = {
              workspace_info: [
                { workspace_id: new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
              ]
            }
            @agent = add_test_esm_agent(@account, ws_info)
            login_as(@agent)
          end

          # it 'returns 400' do
          #   put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: another_workspace.display_id, requester_id: requester.id })[:params]
          #   expect(response).to have_http_status(:bad_request)
          #   expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('api_error_messages.move.invalid_source_client'))])
          # end
        end

        context 'when given requester_id is part of the workspace as agent' do
          before do
            new_workspace.workspace_users.create(user_id: @agent.id)
          end
          let(:params) { { ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: @agent.id } }

          it 'enqueues the worker to update the workspace' do
            allow(SidekiqWorker).to receive(:enqueue).and_call_original
            allow(User).to receive(:current).and_return(@agent)
            allow(@agent).to receive(:privilege?).and_call_original
            allow(@agent).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
            expect(SidekiqWorker).to receive(:enqueue).with(Itil::MoveWorkspace, hash_including(entity_ids: ticket_ids, entity_type: 'ticket', move_ws_params: anything))
            put :move_workspace, params: construct_params(params)[:params]
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when given requester_id is part of the workspace as requester' do
          let(:params) { { ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id } }

          it 'enqueues the worker to update the workspace' do
            allow(User).to receive(:current).and_return(@agent)
            allow(@agent).to receive(:privilege?).and_call_original
            allow(@agent).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
            allow(SidekiqWorker).to receive(:enqueue).and_call_original
            expect(SidekiqWorker).to receive(:enqueue).with(Itil::MoveWorkspace, hash_including(entity_ids: ticket_ids, entity_type: 'ticket', move_ws_params: anything))
            put :move_workspace, params: construct_params(params)[:params]
            expect(response).to have_http_status(:no_content)
          end
        end
      end

      context 'when msp_client_acl is enabled' do
        let(:agent) { add_agent(@account, { role: role.id, user_roles_attributes: agent_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
        let(:agent_role_attributes) do
          [
            { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
          ]
        end

        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end
          let(:group_id) { group.id }

          context 'when requester_id is missing' do
            it 'returns 400' do
              put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, group_id: group.id, responder_id: agent.id })[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('requester_id', :blank)])
            end
          end

          context 'when group_id and responder_id are present' do
            it 'moves the tickets' do
              Sidekiq::Testing.inline! do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id, responder_id: agent.id })[:params]
              end
              expect(response).to have_http_status(:no_content)
              new_tickets.each do |ticket|
                expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                expect(ticket.group_id).to eq(group.id)
                expect(ticket.responder_id).to eq(agent.id)
              end
            end

            context 'when agent is not part of the group' do
              let(:new_group) { create_group(@account, workspace_id: global_workspace_id) }
              let(:group_id) { new_group.id }

              it 'returns 400' do
                Sidekiq::Testing.inline! do
                  put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id, responder_id: agent.id })[:params]
                end
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id_and_group_id', I18n.t('itil.change.tasks.invalid_agent_group'))])
              end
            end
          end

          context 'when group_id and responder_id are not present' do
            it 'moves the tickets' do
              Sidekiq::Testing.inline! do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
              end
              expect(response).to have_http_status(:no_content)
              new_tickets.each do |ticket|
                expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                expect(ticket.group_id).to be_nil
                expect(ticket.responder_id).to be_nil
              end
            end
          end

          context 'when only group_id is present' do
            it 'moves the tickets' do
              Sidekiq::Testing.inline! do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: group.id })[:params]
              end
              expect(response).to have_http_status(:no_content)
              new_tickets.each do |ticket|
                expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                expect(ticket.group_id).to eq(group.id)
                expect(ticket.responder_id).to be_nil
              end
            end

            context 'when group_id is invalid' do
              it 'returns 400' do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: Faker::Number.number.to_i })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', I18n.t('cmdb.contract.invalid_group_id'))])
              end
            end

            context 'when group_id is in wrong format' do
              it 'returns 400' do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, group_id: Faker::Lorem.word })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('group_id', I18n.t('cmdb.contract.invalid_group_id'))])
              end
            end
          end

          context 'when only responder_id is present' do
            it 'moves the tickets' do
              Sidekiq::Testing.inline! do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
              end
              expect(response).to have_http_status(:no_content)
              new_tickets.each do |ticket|
                expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                expect(ticket.group_id).to be_nil
                expect(ticket.responder_id).to eq(agent.id)
              end
            end

            context 'when responder_id is in wrong format' do
              it 'returns 400' do
                put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: Faker::Lorem.word })[:params]
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id', I18n.t('itil.change.tasks.invalid_agent'))])
              end
            end
          end

          context 'when tickets are already assigned to an agent' do
            let(:new_tickets) { Array.new(3) { create_ticket(workspace_id: primary_workspace.display_id, responder_id: agent.id) } }

            context 'when the assigned agent is part of the new client' do
              let(:agent_role_attributes) do
                [
                  { role_id: role.id, workspace_id: new_workspace.display_id, assignment_scope: scope }
                ]
              end
              let(:workspace_info) do
                [
                  {
                    workspace_id: new_workspace.display_id,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
                  }
                ]
              end
              it 'does not change the responder_id' do
                Sidekiq::Testing.inline! do
                  put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
                end
                expect(response).to have_http_status(:no_content)
                new_tickets.each do |ticket|
                  expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                  expect(ticket.responder_id).to eq(agent.id)
                end
              end
            end
          end

          context 'when tickets are already assigned to a group' do
            let(:new_tickets) { Array.new(3) { create_ticket(workspace_id: primary_workspace.display_id, responder_id: agent.id, group_id: group.id) } }

            context 'when tickets are already assigned to an agent' do
              context 'when the assigned agent is part of the new client' do
                let(:agent_role_attributes) do
                  [
                    { role_id: role.id, workspace_id: new_workspace.display_id, assignment_scope: scope }
                  ]
                end
                let(:workspace_info) do
                  [
                    {
                      workspace_id: new_workspace.display_id,
                      observer_of: [],
                      member_of: [],
                      roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
                    }
                  ]
                end

                it 'does not change the responder_id' do
                  Sidekiq::Testing.inline! do
                    put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
                  end
                  expect(response).to have_http_status(:no_content)
                  new_tickets.each do |ticket|
                    expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                    expect(ticket.responder_id).to eq(agent.id)
                  end
                end
              end

              context 'when the assigned agent is not part of the group' do
                let(:new_group) { create_group(@account, workspace_id: global_workspace_id) }
                let(:group_id) { new_group.id }
                it 'nullifies the responder_id' do
                  Sidekiq::Testing.inline! do
                    put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id })[:params]
                  end
                  expect(response).to have_http_status(:no_content)
                  new_tickets.each do |ticket|
                    expect(ticket.reload.workspace_id).to eq(new_workspace.display_id)
                    expect(ticket.responder_id).to be_nil
                  end
                end
              end
            end
          end
        end

        context 'when user does not have access to the workspace' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: primary_workspace.display_id, assignment_scope: scope }
            ]
          end
          before do
            new_client.workspace_users.create(user_id: requester.id)
          end

          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_client.display_id, requester_id: requester.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('flash.agents.user_not_mapped_to_workspace'))])
          end
        end

        context 'when agent does not have access to the workspace' do
          let(:new_client) { create_client }
          let(:agent_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'returns 400' do
            put :move_workspace, params: construct_params({ ids: ticket_ids, workspace_id: new_workspace.display_id, requester_id: requester.id, responder_id: agent.id })[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('responder_id', I18n.t('itil.change.tasks.invalid_agent'))])
          end
        end
      end
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    it 'should not create ticket ' do
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      user = User.first
      params = ticket_params_hash.merge(status: 2, requester_id: user.id, workspace_id: 2, department_id: 3)
      post :create, construct_params({}, params.except(:due_by, :fr_due_by))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    describe '#split_ticket' do
      let(:role) { create_role(privilege_list: %w[manage_tickets merge_or_split_ticket]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:note) { create_note(user_id: user.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], incoming: true) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      # Shared examples for split_ticket specs
      shared_examples 'successful split ticket' do
        it 'splits the note and creates a new ticket' do
          post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
          expect(response).to have_http_status(:created)
          expect(parsed_response['ticket']['description']).to eq(note.body)
        end
      end

      shared_examples 'access denied for split ticket' do
        it 'renders access denied' do
          post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id)
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
        end
      end

      shared_examples 'split ticket scope behaviors' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'successful split ticket'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful split ticket'

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }
            let(:workspace_info) do
              [
                {
                  workspace_id: global_workspace_id,
                  observer_of: [],
                  member_of: [group_id],
                  roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                }
              ]
            end

            include_examples 'access denied for split ticket'
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'successful split ticket'

          context 'when responder is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            include_examples 'access denied for split ticket'
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful split ticket'

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            include_examples 'access denied for split ticket'
          end
        end
      end

      shared_examples 'split ticket scope behaviors with access denied' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'access denied for split ticket'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for split ticket'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'access denied for split ticket'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for split ticket'
        end
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          include_examples 'split ticket scope behaviors'
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          include_examples 'split ticket scope behaviors'
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'split ticket scope behaviors'
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'split ticket scope behaviors with access denied'
        end
      end
    end
  end

  private

  def create_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new(
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: option_params[:form_type] || 3,
      rule_data: option_params[:rule_data] || {action_data: {action: [{name: %w(responder_id group_id), property: 'mandate'}]}, condition_data: {all: nil}},
      state: 3,
      flags: option_params[:flag] || 13,
      rule_type: option_params[:rule_type] || 3,
      workspace_id: option_params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    )
    @business_rule.position = 1
    @business_rule.save
    @business_rule
  end

  def create_resolution_business_rule
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new(resolution_business_rule_attributes)
    @business_rule.position = 1
    @business_rule.save
    @business_rule
  end

  def resolution_business_rule_attributes
    {
      name: 'Mandate resolution note on resolving tickets',
      description: 'Business rule to mandate resolution notes when status is changed to resolved or closed',
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
      rule_data: resolution_rule_data,
      state: BusinessRules::Constants::STATE[:active],
      flags: BusinessRules::Constants::FLAGS[:is_reversible] | BusinessRules::Constants::FLAGS[:has_default_form_action],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both],
      workspace_id: Workspace.primary_workspace_display_id
    }
  end

  def resolution_rule_data
    {
      'action_data' => {
        'action' => [
          {
            'name' => %w[resolution_notes_data],
            'property' => 'mandate'
          }
        ]
      },
      'condition_data' => {
        'all' => [
          {
            'name' => 'status',
            'value' => Ticket::TicketField::TicketStatus::RESOLVED_STATUSES,
            'operator' => 'includes',
            'evaluate_on' => 'ticket'
          },
          {
            'name' => 'ticket_type',
            'value' => 'Incident',
            'operator' => 'is',
            'evaluate_on' => 'current_entity'
          }
        ]
      }
    }
  end

  def mock_admin_user
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
  end

  def tickets(count)
    tickets = []
    count.times do
      tickets << create_ticket(ticket_params_hash)
    end
    tickets
  end

  def ws_ticket_params_hash(options: {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params_hash = { email: email, description: description, subject: subject,
                    priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1,
                    due_by: 14.days.since.iso8601, workspace_id: options[:workspace_id], fr_due_by: 1.day.since.iso8601, custom_fields: {} }
    params_hash
  end

  def ticket_params_hash(options: {})
    # cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                      priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                      due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: {} }
    params_hash
  end

  def update_ticket_params_hash(ticket_type = 'Incident')
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    @update_group ||= create_group_with_agents(@account, agent_list: [agent.id])
    params_hash = { description: description, subject: subject, priority: 4, status: 2, type: ticket_type,
                    responder_id: agent.id, source: 3, tags: %w[update_tag1 update_tag2],
                    due_by: 12.days.since.iso8601, fr_due_by: 4.days.since.iso8601, group_id: @update_group.id }
    params_hash
  end

  def fetch_ticket
    ticket = Account.current.tickets.where('source != ?', 10).last || create_ticket(ticket_params_hash)
    ticket
  end

  def enable_esm
    @account.technicians.first.make_current
  end

  def give_access_for_workspaces
    allow_any_instance_of(Ticket::TicketsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:accessible_workspace).and_return(true)
  end

  def destroy_business_rule
    @business_rule.destroy if @business_rule
    Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
  end

  def create_closure_rules(workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @closure_rules = FactoryBot.build(:config,
      account_id: @account.id,
      config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
      config_type: ::Config::TYPES[:closure_rules_ticket],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f,
      workspace_id: workspace_id)
    @closure_rules.save
  end

  def destroy_closure_rules
    @closure_rules.destroy if @closure_rules
  end

  def ticket_mapping_setup
    Account.current.flexifield_def_entries.destroy_all
    ticket_one = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_two = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_three = create_ticket({workspace_id: primary_workspace.display_id})
    TicketMappings.create(predecessor_ticket_id: ticket_one.id, successor_ticket_id: ticket_two.id, account_id: @account.id)
    TicketMappings.create(predecessor_ticket_id: ticket_two.id, successor_ticket_id: ticket_three.id, account_id: @account.id)
    return [ticket_one, ticket_two, ticket_three]
  end

  def enable_move_ws_checks
    give_access_for_workspaces
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
    end
    @agent.workspace_privileges.create({ workspace_id: Workspace.primary_workspace_display_id })
  end

  def disable_move_ws_checks

    @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
  end

  def link_problem(ticket, problem)
    map_itil_records(ticket, problem.id, :problem, :link)
  end

  def get_authorization(scope_value, privilege_list = nil)
    privilege_list = privilege_list || %w(manage_tickets 0 delete_ticket)
    role = create_role( { name: Faker::Name.name, privilege_list: privilege_list})
    role_arr = [{ role_id: role.id, scope: scope_value }]
    restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
  end

  def assoicate_parent_child_tickets(parent_ticket, child_ticket)
    association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
    association.save
  end

  def workspace_setup

    allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
    add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets]})
    Account.current.flexifield_def_entries.destroy_all
  end

  def export_params_constructor
    export_params = { data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
    ticket_state_filter: 'created_at', date_filter: '30', start_date: '', end_date: '', export_fields: { display_id: 'Ticket Id',
    subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', source_name: 'Source',
    ticket_type: 'Type', department_name: 'Department', requester_name: 'Requester Name', requester_info: 'Requester Email', responder_name: 'Agent',
    group_name: 'Group', created_at: 'Created Time', due_by: 'Due by Time', resolved_at: 'Resolved Time', closed_at: 'Closed Time', updated_at: 'Last Updated Time', first_response_time: 'Initial Response Time',
    time_tracked_hours: 'Time Tracked', first_res_time_bhrs: 'First Response Time (in Hrs)', resolution_time_bhrs: 'Resolution Time (in Hrs)', outbound_count: 'Agent interactions', inbound_count: 'Customer interactions',
    resolution_status: 'Resolution Status', first_response_status: 'First Response Status', ticket_tags: 'Tags', ticket_survey_results: 'Survey Result', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item' }, custom_fields: {} }
    export_params
  end

  def scenario_tag_update_model_changes(key, tags, scn_automator, ticket)
    {}.tap do |tag_hash|
      tag_hash[:scenario_executed] = { id: scn_automator.id, name: scn_automator.name }
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  def tag_update_model_changes(key, tags, ticket)
    {}.tap do |tag_hash|
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end
end
