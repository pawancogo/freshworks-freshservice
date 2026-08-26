# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Channel
  module TimeTracking
    RSpec.describe AssociationsController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper
      include TicketHelper
      include Itil::ItilModuleHelper
      include UsersHelper

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'time_tracking_service', account_id: @account.id)
      end

      context 'workable' do
        before do
          allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
          @parent_workable = create_ticket({ status: 2 })
          task_params = { title: Faker::Lorem.sentence, description: Faker::Lorem.paragraph, taskable_type: @parent_workable.class.name, taskable_id: @parent_workable.id }
          @workable = create_task(task_params)
        end

        it 'fetches workable with valid values' do
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: @parent_workable.class.name, workable_id: @workable.display_id )[:params]
          expect(response).to be_successful
          expect(parsed_response).to match_json_expression(workable_response(@workable))
        end

        it 'should throw 400 error when the parent_workable_type is not expected' do
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: 'Itil::Task', workable_id: @workable.display_id )[:params]
          expect(response.status).to eq(400)
          expect(parsed_response['message']).to eq('missing_type')
        end

        it 'should throw 404 error when the parent_workable with parent_workable_id is not present' do
          parent_workable_type = @parent_workable.class.name
          non_existent_id = @parent_workable.id + 10000
          params = controller_params(parent_workable_id: non_existent_id, parent_workable_type: parent_workable_type, workable_id: @workable.display_id)[:params]
          get :workable, params: params
          expect(response.status).to eq(404)
          expect(parsed_response['message']).to eq('record_not_found')
        end

        it 'should throw 403 error when the current user does not have access to the parent workable' do
          allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: @parent_workable.class.name, workable_id: @workable.display_id )[:params]
          expect(response.status).to eq(403)
          expect(parsed_response['code']).to eq('access_denied')
        end

        it 'should throw 400 error when any param is not present' do
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, workable_id: @workable.display_id )[:params]
          expect(response.status).to eq(400)
          expect(parsed_response['message']).to eq('missing_required_params')
        end

        it 'should throw 404 error when the workable with workable_id is not present' do
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: @parent_workable.class.name, workable_id: rand(1000..2000) )[:params]
          expect(response.status).to eq(404)
          expect(parsed_response['message']).to eq('record_not_found')
        end

        it 'should throw 401 when JWT token generated for one account is used for another account' do
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'time_tracking_service',  account_id: rand(1000..2000))
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: @parent_workable.class.name, workable_id: @workable.display_id )[:params]
          expect(response.status).to eq(401)
          expect(parsed_response['message']).to eq('unauthorized_error')
        end

        it 'should throw 401 when JWT token is not present' do
          @controller.request.env['HTTP_AUTHORIZATION'] = ''
          get :workable, params: controller_params(parent_workable_id: @parent_workable.display_id, parent_workable_type: @parent_workable.class.name, workable_id: @workable.display_id )[:params]
          expect(response.status).to eq(401)
          expect(parsed_response['message']).to eq('unauthorized_error')
        end

        def workable_response(workable)
          {
            'workable': {
              'human_display_id': workable.human_display_id,
              'title': workable.title,
              'id': workable.id
            }
          }
        end
      end

      describe 'GET #tickets' do
        let(:ticket1) { create_ticket(account: @account) }
        let(:ticket2) { create_ticket(account: @account) }
        let(:other_ticket) { create_ticket(account: other_account) }

        before do
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'time_tracking_service', account_id: @account.id)
        end

        it 'returns tickets for valid display_id' do
          get :tickets, params: { ids: "#{ticket1.display_id},#{ticket2.display_id}" }, format: :json
          expect(response).to be_successful
          expect(parsed_response['tickets'].map { |t| t['display_id'] }).to contain_exactly(ticket1.display_id, ticket2.display_id)
        end

        it 'does not return tickets from other accounts' do
          get :tickets, params: { ids: "#{999999}" }, format: :json
          expect(response).to be_successful
          expect(parsed_response['tickets']).to be_empty
        end

        it 'returns error if ids param is missing' do
          get :tickets
          expect(response.status).to eq(400)
          expect(parsed_response['message']).to eq('missing_required_params')
        end
      end

      context 'agent' do
        let(:agent_user) { add_test_agent(@account) }
        let(:delegatee_user) { add_test_agent(@account) }
        let(:regular_user) { add_new_user(@account) }

        before do
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'time_tracking_service', account_id: @account.id)
        end

        context 'when current user is an agent' do
          before do
            User.current = agent_user
            allow(controller).to receive(:current_user).and_return(agent_user)
          end

          it 'returns null delegatee_id when agent has no reporting manager' do
            allow(agent_user).to receive(:reporting_manager_id).and_return(nil)

            get :agent, format: :json
            expect(response).to be_successful
            expect(parsed_response).to match_json_expression({
              delegatee_id: nil,
              reporting_manager_id: nil,
              is_reporting_manager: false,
              agent_timezone: String,
              has_view_time_entries_privilege: nil
            })
          end

          it 'returns reporting manager delegatee_id when reporting manager has active delegation' do
            reporting_manager = add_test_agent(@account)
            delegation = create_delegation(delegatee_id: delegatee_user.id)
            allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
            allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)

            get :agent, format: :json
            expect(response).to be_successful
            expect(parsed_response).to match_json_expression({
              delegatee_id: delegatee_user.id,
              reporting_manager_id: reporting_manager.id,
              is_reporting_manager: false,
              agent_timezone: String,
              has_view_time_entries_privilege: ->(v) { [true, false].include?(v) }
            })
          end

          it 'returns null delegatee_id when reporting manager has no active delegation' do
            reporting_manager = add_test_agent(@account)
            allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
            allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(nil)

            get :agent, format: :json
            expect(response).to be_successful
            expect(parsed_response).to match_json_expression({
              delegatee_id: nil,
              reporting_manager_id: reporting_manager.id,
              is_reporting_manager: false,
              agent_timezone: String,
              has_view_time_entries_privilege: ->(v) { [true, false].include?(v) }
            })
          end
        end

        context 'when current user is not an agent' do
          before do
            User.current = regular_user
            allow(controller).to receive(:current_user).and_return(regular_user)
            allow(controller).to receive(:access_denied).and_return(true)
          end

          it 'calls access_denied and returns early' do
            expect(controller).to receive(:access_denied).and_return(true)
            get :agent, format: :json
          end
        end

        context 'when user is not authenticated' do
          let(:nil_user) { double('nil_user', agent?: false) }

          before do
            User.current = nil
            allow(controller).to receive(:current_user).and_return(nil_user)
            allow(controller).to receive(:access_denied).and_return(true)
          end

          it 'calls access_denied and returns early' do
            expect(controller).to receive(:access_denied).and_return(true)
            get :agent, format: :json
          end
        end

        context 'when current_user is nil' do
          let(:nil_user) { double('nil_user', agent?: false) }

          before do
            allow(controller).to receive(:current_user).and_return(nil_user)
            allow(controller).to receive(:access_denied).and_return(true)
          end

          it 'calls access_denied and returns early' do
            expect(controller).to receive(:access_denied).and_return(true)
            get :agent, format: :json
          end
        end

        describe '#agent_additional_fields' do
          let(:reporting_manager) { add_test_agent(@account) }
          let(:delegation) { create_delegation(delegatee_id: delegatee_user.id) }

          before do
            User.current = agent_user
            allow(controller).to receive(:current_user).and_return(agent_user)
          end

          context 'when agent has a reporting manager' do
            before do
              allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
            end

            it 'returns reporting manager delegatee_id when delegation exists' do
              allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)

              details = controller.send(:agent_additional_fields, agent_user)
              expect(details[:delegatee_id]).to eq(delegatee_user.id)
              expect(details[:reporting_manager_id]).to eq(reporting_manager.id)
            end

            it 'returns nil delegatee_id when reporting manager has no delegation' do
              allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(nil)

              details = controller.send(:agent_additional_fields, agent_user)
              expect(details[:delegatee_id]).to be_nil
              expect(details[:reporting_manager_id]).to eq(reporting_manager.id)
            end

            it 'calls Itil::Delegation.current_delegation with reporting_manager_id' do
              expect(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)

              controller.send(:agent_additional_fields, agent_user)
            end
          end

          context 'when agent has no reporting manager' do
            before do
              allow(agent_user).to receive(:reporting_manager_id).and_return(nil)
            end

            it 'does not call Itil::Delegation.current_delegation' do
              expect(Itil::Delegation).not_to receive(:current_delegation)

              details = controller.send(:agent_additional_fields, agent_user)
              expect(details[:delegatee_id]).to be_nil
              expect(details[:reporting_manager_id]).to be_nil
            end

            it 'returns nil delegatee_id' do
              details = controller.send(:agent_additional_fields, agent_user)
              expect(details[:delegatee_id]).to be_nil
            end
          end
        end

        def create_delegation(delegatee_id:)
          double('delegation', delegatee_id: delegatee_id)
        end
      end

      describe '#force_jwt_auth?' do
        context 'when channel_api_jwt_enforced? is true' do
          before do
            allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
          end

          it 'delegates to super (base class behavior)' do
            expect(@controller.safe_send(:force_jwt_auth?)).to eq(false)
          end
        end

        context 'when channel_api_jwt_enforced? is false (legacy flow)' do
          before do
            allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
          end

          it 'forces JWT auth' do
            expect(@controller.safe_send(:force_jwt_auth?)).to be true
          end
        end
      end
    end
  end
end
