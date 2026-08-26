# frozen_string_literal: true
require 'spec_helper'
Dir.glob(Rails.root.join('api/app/controllers/api_integrations/application_widget_controller.rb')) do |file|
  require file
end
module ApiIntegrations
  RSpec.describe ApplicationWidgetController, type: :controller, v2_controller: true do
    include ::ApplicationWidgetTestHelper
    include ::ControllerTestHelper
    include ::GroupsTestHelper
    include ::Ticket::TicketsTestHelper
    include ::Itil::ProblemHelper
    include ::Itil::ReleaseHelper

    before do
      setup
      common_setup
    end

    def common_setup
      allow_any_instance_of(::Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    end

    def request_params
      { version: "_", format: :json }
    end

    def freeze_time(&_block)
      time = Time.zone.now
      Timecop.freeze(time)
      yield
      Timecop.return
    end

    describe '#widget API' do
      context 'failure cases' do
        it 'missing request params' do
          # missing item_id
          get :widget, params: controller_params({ app_name: 'jira', module_id: 1 })[:params]
          assert_response 400
          expect(JSON.parse(@response.body)).to(eq(missing_params_response('item_id')))

          # missing module_id
          get :widget, params: controller_params({ app_name: 'jira', item_id: 4 })[:params]
          assert_response 400
          expect(JSON.parse(@response.body)).to(eq(missing_params_response('module_id')))

          # missing module_id, item_id
          get :widget, params: controller_params({ app_name: 'jira' })[:params]
          assert_response 400
          expect(JSON.parse(@response.body)).to(eq(multi_missing_response))
        end

        it 'invalid fetch jira widget' do
          # Invalid item_id passed
          get :widget, params: controller_params({ app_name: 'jira', module_id: 1, item_id: 'x' })[:params]
          assert_response 400
          expect(JSON.parse(@response.body)).to(eq(invalid_item_id_response))

          # Invalid app_name passed
          get :widget, params: controller_params({ app_name: 'jira_invalid', module_id: 1, item_id: get_valid_ticket_id })[:params]
          assert_response 400
          expect(JSON.parse(@response.body)).to(eq(invalid_response))
        end
      end

      context 'private' do
        before(:each) do
          expect_any_instance_of(ApiIntegrations::ApplicationWidgetController).to receive(:verify_ticket_permission).and_return(true)
        end

        it 'fetch jira widget fail' do
          expect_any_instance_of(ApiIntegrations::ApplicationWidgetController).to receive(:note_parser).and_raise(ArgumentError.new)
          @jira_app = get_jira_app(@account)
          ticket_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_id)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get(:widget, params: controller_params(app_name: 'jira', module_id: 1, item_id: ticket_id)[:params])
          assert_response(500)
          expect(JSON.parse(@response.body)).to(eq(exception_response))
        end

        it 'fetch logmein widget' do
          ticket_dis_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_dis_id)
          @logmein_app = get_logmein_app(@account)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          freeze_time do
            get(:widget, params: controller_params(app_name: 'logmein', module_id: 1, item_id: ticket_dis_id)[:params])
            assert_response(200)
            expect(JSON.parse(@response.body)).to(eq(logmein_widget_hash(@account, ticket, @logmein_app)))
          end
        end

        it 'fetch pagerduty widget' do
          ticket_dis_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_dis_id)
          @pagerduty_app = get_pagerduty_app(@account)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          freeze_time do
            get(:widget, params: controller_params(app_name: 'pagerduty', module_id: 1, item_id: ticket_dis_id)[:params])
            assert_response(200)
            expect(JSON.parse(@response.body)).to(eq(pagerduty_widget_hash(@account, ticket, @pagerduty_app)))
          end
        end

        it 'fetch sugarcrm widget' do
          ticket_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_id)
          @sugarcrm_app = get_sugarcrm_app(@account)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get(:widget, params: controller_params(app_name: 'sugarcrm', module_id: 1, item_id: ticket_id)[:params])
          assert_response(200)
          expect(JSON.parse(@response.body)).to(eq(sugarcrm_widget_hash(@account, ticket, @sugarcrm_app)))
        end

        it 'fetch harvest widget' do
          ticket_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_id)
          @harvest_app = get_harvest_app(@account)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get(:widget, params: controller_params(app_name: 'harvest', module_id: 1, item_id: ticket_id)[:params])
          assert_response(200)
          expect(JSON.parse(@response.body)).to(eq(harvest_widget_hash(@account, ticket, @harvest_app)))
        end

        it 'fetch pivotal tracker widget' do
          ticket_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_id)
          @pivotal_tracker_app = get_pivotal_tracker_app(@account)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get(:widget, params: controller_params(app_name: 'pivotal_tracker', module_id: 1, item_id: ticket_id)[:params])
          assert_response(200)
          expect(JSON.parse(@response.body)).to(eq(pivotal_tracker_widget_hash(@account, ticket, @pivotal_tracker_app)))
        end

        it 'test_fetch_office365_widget' do
          ticket_dis_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_dis_id)
          @office_app = get_office365_app(@account)
          intg_res = create_intg_resource(@office_app, ticket.id)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get :widget, params: controller_params({ app_name: 'office365', module_id: 1, item_id: ticket_dis_id })[:params]
          assert_response 200
          expect(JSON.parse(@response.body)).to(eq(office_widget_hash(@account, ticket, @office_app, intg_res)))
        end

        it 'test_fetch_office365_widget_for_archived_ticket' do
          stub_archival_params
          ticket = get_archived_ticket
          intg_res = create_intg_resource(@office_app, ticket.id)
          Archive::TicketWorker.new.perform(ticket_id: ticket.id)
          get :widget, params: controller_params({ app_name: 'office365', module_id: 1, item_id: ticket.display_id })[:params]
          assert_response 200
          expect(JSON.parse(@response.body)).to(eq(office_widget_hash(@account, ticket, @office_app, intg_res)))
        end

        it 'returns office widget hash with allow_schedule_meeting set to false' do
          ticket_dis_id = get_valid_ticket_id
          ticket = @account.tickets.find_by(display_id: ticket_dis_id)
          @office_app = get_office365_app(@account, allow_schedule_meeting: false)
          intg_res = create_intg_resource(@office_app, ticket.id)
          ticket.update(update_model_params_hash)
          login_as(ticket.responder)
          get :widget, params: controller_params({ app_name: 'office365', module_id: 1, item_id: ticket_dis_id })[:params]
          assert_response 200
          expect(JSON.parse(@response.body)).to(eq(office_widget_hash(@account, ticket, @office_app, intg_res, allow_schedule_meeting: false)))
        end

        after do
          allow_any_instance_of(::Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
          @jira_app.destroy if @jira_app
          @logmein_app.destroy if @logmein_app
          @sugarcrm_app.destroy if @sugarcrm_app
          @harvest_app.destroy if @harvest_app
          @pivotal_tracker_app.destroy if @pivotal_tracker_app
        end
      end
    end

    describe '#list_apps API' do
      it 'ticket details app list business agents' do
        allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
        allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
        get(:list_apps, params: controller_params(page_key: 'ticket_details')[:params])
        assert_response(200)
        expect(JSON.parse(@response.body)).to(eq(widget_apps_list_hash(@account)))
      end

      %w(ticket_details problem_details change_details release_details).each do |page|
        it "#{page} - installed apps list" do
          get(:list_apps, params: controller_params(page_key: page)[:params])
          assert_response(200)
        end
      end
    end

    private

    def get_valid_ticket_id
      @ticket = create_ticket({ status: 1, source: 2 })
      @ticket.display_id
    end

    def get_valid_problem_id
      @problem = create_problem
      @problem.display_id
    end

    def get_valid_release_id
      @release ||= create_release({owner_id: @agent.id})
      @release.display_id
    end

    def get_archived_ticket
      ticket = create_ticket({ status: 5, source: 2 })
      @office_app = get_office365_app(@account)
      ticket.update(update_model_params_hash)
      login_as(ticket.responder)
      ticket
    end

    def stub_archival_params
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    end
  end
end
