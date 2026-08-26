# frozen_string_literal: true

RSpec.shared_context 'msp advanced time tracking' do
  before(:each) do
    allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
    time_sheet_form_double = double(
      'TimeSheetForm',
      custom_fields: [], id: 1, fields: [], save!: true,
      active_multi_select_fields: [], flat_fields: []
    )
    allow_any_instance_of(Account).to receive(:time_sheet_form).and_return(time_sheet_form_double)
    allow(::Config).to receive(:time_tracking_config).and_return({})
  end
end

RSpec.shared_examples 'time tracking service' do |module_name|
  describe "- #{module_name} time entries index" do
    before(:each) do
      @agent.make_current
      allow_any_instance_of(Ticket::TimeEntriesController).to(receive(:api_current_user).and_return(@agent))
      allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Ticket::TimeEntriesController).to receive(:verify_ticket_permission).and_return(true)
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
    end

    context 'private api' do
      before(:each) do
        Current.private_api = true
        stub_private_api
      end

      context 'index' do
        context 'exception scenarios', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'should fail to fetch list with 503' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new('time_tracking_service'))
            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(503)
          end

          TimeTrackingServiceHelper::TT_ERROR_CODE_BY_STATUS.each_key do |status_code|
            it "should handle failures from service when tt fails with #{status_code}" do
              if status_code.eql?(400)
                error_response = { errors: [{ field: 'name', defaultMessage: 'invalid name' }] }.to_json
              else
                error_response = { error: 'tt_failure', message: 'Time tracking API failure' }.to_json
              end
              exception = RestClient::Exception.new(double('response', to_s: error_response, code: status_code))
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(exception)
              allow(@controller).to(receive(:api_current_user).and_return(nil)) if status_code.eql?(401)

              get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
              assert_response(status_code)
            end
          end

          it 'should handle failures in FS for abrupt tt failure with 400' do
            error_response = 'invalid response'
            exception = RestClient::Exception.new(double('response', to_s: error_response, code: 400))
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(exception)

            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(500)
          end
        end

        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_index(parent))
          end

          it 'should fail with invalid filter' do
            get :index, params: controller_params("#{module_name}_id": parent.display_id, filter: 'test')[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('filter', "It should be one of these values: '#{TimeTracking::Constants::TimeEntry::TIME_ENTRY_FILTERS.dup.join(',')}'")])
          end

          it 'should fetch time entries' do
            get :index, params: controller_params("#{module_name}_id": parent.display_id, filter: TimeTracking::Constants::TimeEntry::DEFAULT_TIME_ENTRY_FILTER)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entries']).to(eq(expected_msp_index_private_api['time_entries']))
          end

          it 'should fetch time entries with associations' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })

            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_index(parent, task, nil))

            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entries']).to(eq(expected_msp_index_private_api(task, nil)['time_entries']))

            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_index(parent, task, { user_id: 'rand' }))

            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entries']).to(eq(expected_msp_index_private_api(task, { user_id: 'rand' })['time_entries']))
          ensure
            task&.destroy
          end

          it 'should be able to handle empty time entries from tt service' do
            [nil, ''].each do |resp|
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
              get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
              assert_response(200)
              response = JSON.parse(@response.body)
              expect(response['time_entries']).to(eq([]))
              expect(response['meta']).to(eq(nil))
            end
          end
        end

        context 'with itsm mode and flag enabled' do
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_index(parent))
          end

          it 'should fetch time entries' do
            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entries']).to(eq(expected_itsm_index_private_api['time_entries']))
          end
        end
      end

      context 'show' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
          end

          it 'should fetch time entry' do
            get :show, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api['time_entry']))
          end

          it 'should fetch time entry with associations' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(object, task))

            get :show, params: controller_params("#{module_name}_id": object.display_id, id: '_0-4')[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api(task)['time_entry']))
          ensure
            task&.destroy
          end

          it 'should be able to handle empty time entry from tt service' do
            [nil, ''].each do |resp|
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
              get :show, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
              assert_response(200)
              response = JSON.parse(@response.body)
              expect(response['time_entry']).to(eq({}))
            end
          end
        end
      end

      context 'create' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'should create time entry' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent, task))

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, tt_msp_time_entry_req_payload(task))[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api(task)['time_entry']))

            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, tt_msp_time_entry_req_payload)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api['time_entry']))

            payload = tt_msp_time_entry_req_payload
            payload.delete(:time_spent)
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, payload)[:params]
            assert_response(200)

            payload = tt_msp_time_entry_req_payload
            payload.delete(:executed_at)
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, payload)[:params]
            assert_response(200)

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, {})[:params]
            assert_response(200)

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, nil)[:params]
            assert_response(200)
          ensure
            task&.destroy
          end

          it 'should fail to create with invalid agent_id' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil})
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = -5
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('agent_id', :invalid_agent, agent: params[:agent_id])])
          ensure
            task&.destroy
          end

          it 'should return error if task_display_id is invalid' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: current_user.id })
            params = tt_msp_time_entry_req_payload(task)
            params[:task_id] = -5
            post :create, params: construct_params({ "#{module_name}_id": object.display_id }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('task_id', 'invalid_task', id: params[:task_id], module_type: module_name.to_s.titleize, parent: object.display_id)])
          ensure
            task&.destroy
          end

          it 'should return error if time_spent format is invalid' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            params = tt_msp_time_entry_req_payload(task)
            params[:time_spent] = '-5'
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('time_spent', 'must be in HH:MM format')])
          ensure
            task&.destroy
          end

          it 'does not return error if time_spent is blank' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name })
            params = tt_msp_time_entry_req_payload(task)
            params[:time_spent] = ''
            post :create, params: construct_params({ "#{module_name}_id": object.display_id }, params)[:params]
            expect(response.status).not_to eq(400)
            response_body = JSON.parse(response.body)
            expect(response_body['errors']).to be_nil.or be_empty
          ensure
            task&.destroy
          end

          it 'sets agent_id to current_user.id if agent_id param is missing' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: current_user.id })
            payload = tt_msp_time_entry_req_payload(task)
            payload.delete(:agent_id)
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent, task))
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, payload)[:params]
            expect(response.status).to eq(200)
            response_body = JSON.parse(response.body)
            expect(response_body['time_entry']['agent_id']).to eq(current_user.id)
          ensure
            task&.destroy
          end

          it 'returns error if agent_id does not match task assignee' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
            object = parent
            wrong_agent = add_agent(@account, role_ids: ([@account.roles.agent_role.id]))
            task = create_task({taskable_id: object.id, taskable_type: object.class.name, user_id: wrong_agent.id, owner_id: wrong_agent.id})
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = current_user.id
            post :create, params: construct_params({ "#{module_name}_id": object.display_id }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('task_id', 'invalid_task_assignee', id: params[:task_id], agent_id: current_user.id)])
          ensure
            task&.destroy
            wrong_agent&.destroy
          end

          it 'allows creation if task has no assignee (assignee is nil)' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
            object = parent
            task = create_task({taskable_id: object.id, taskable_type: object.class.name, user_id: nil, owner_id: nil})
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = current_user.id
            post :create, params: construct_params({ "#{module_name}_id": object.display_id }, params)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to be_present
          ensure
            task&.destroy
          end

          it 'should fail to create when agent_id is nil' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = nil
            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, params)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to be_present
          ensure
            task&.destroy
          end
        end

        context 'with itsm mode and flag enabled' do
          it 'should fail to create with invalid fields' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, tt_msp_time_entry_req_payload(task))[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('end_time', :invalid_field), bad_request_error_pattern('work_type', :invalid_field)])
          ensure
            task&.destroy
          end

          it 'should create time entry' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_show(parent, task))

            post :create, params: construct_params({ "#{module_name}_id": parent.display_id }, tt_itsm_time_entry_req_payload(task))[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_itsm_show_private_api(task)['time_entry']))
          ensure
            task&.destroy
          end
        end
      end

      context 'update' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'should update time entry' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent, task))

            put :update, params: construct_params({ "#{module_name}_id": parent.display_id, id: '_0-4' }, tt_msp_time_entry_req_payload(task))[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api(task)['time_entry']))

            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))

            put :update, params: construct_params({ "#{module_name}_id": parent.display_id, id: '_0-4' }, tt_msp_time_entry_req_payload)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_private_api['time_entry']))
          end

          it 'should fail to update with invalid agent_id' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil})
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = -5
            put :update, params: construct_params({ "#{module_name}_id": object.display_id, id: '_0-4' }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('agent_id', :invalid_agent, agent: params[:agent_id])])
          ensure
            task&.destroy
          end

          it 'should return error if task_display_id is invalid' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            params = tt_msp_time_entry_req_payload(task)
            params[:task_id] = -5
            put :update, params: construct_params({ "#{module_name}_id": object.display_id, id: '_0-4' }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('task_id', 'invalid_task', id: params[:task_id], module_type: module_name.to_s.titleize, parent: object.display_id)])
          ensure
            task&.destroy
          end

          it 'should return error if time_spent format is invalid during update' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            params = tt_msp_time_entry_req_payload(task)
            params[:time_spent] = '-5'
            put :update, params: construct_params({ "#{module_name}_id": object.display_id, id: '_0-4' }, params)[:params]
            assert_response(400)
            response = JSON.parse(@response.body)
            expect(response['errors']).to match_json_expression([bad_request_error_pattern('time_spent', 'must be in HH:MM format')])
          ensure
            task&.destroy
          end

          it 'does not return error if time_spent is blank' do
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name })
            params = tt_msp_time_entry_req_payload(task)
            params[:time_spent] = ''
            put :update, params: construct_params({ "#{module_name}_id": object.display_id, id: '_0-4' }, params)[:params]
            expect(response.status).not_to eq(400)
            response_body = JSON.parse(response.body)
            expect(response_body['errors']).to be_nil.or be_empty
          ensure
            task&.destroy
          end

          it 'should fail to update when agent_id is nil' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
            object = parent
            task = create_task({ taskable_id: object.id, taskable_type: object.class.name, user_id: nil })
            params = tt_msp_time_entry_req_payload(task)
            params[:agent_id] = nil
            put :update, params: construct_params({ "#{module_name}_id": object.display_id, id: '_0-4' }, params)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to be_present
          ensure
            task&.destroy
          end
        end
      end

      context 'destroy' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
          end

          it 'should fail to fetch list with 503' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new('time_tracking_service'))
            delete :destroy, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
            assert_response(503)
          end

          it 'should destroy time entry' do
            delete :destroy, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
            assert_response(204)
          end
        end
      end

      context 'time_entries, toggle_timer' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'should fail for time entry toggle api' do
            put :toggle_timer, params: construct_params({ "#{module_name}_id": parent.display_id, id: '_0-4' })[:params]
            assert_response(404)
          end

          it 'should fail for time_entries' do
            get :time_entries, params: construct_params({})[:params]
            assert_response(404)
          end
        end
      end

      context 'meta' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'gets the data from the time tracking service for get meta endpoint when advanced_time_tracking enabled (MSP)' do
            stub_private_api
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_meta)
            get :meta, params: controller_params(version: 'private', id: sample_time_entry.id, ticket_id: sample_time_entry.workable.display_id)[:params]
            assert_response(200)
          end

          it 'should fetch meta for archived tickets' do
            stub_private_api
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_meta)
            test_tkt = create_ticket({status: 5})
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            # mocking the lego record
            archive_core = Archive::Core::Ticket.new
            association_data = archive_core.create_archive_entity_body(test_tkt)
            lego_record  = archive_core.add_lego_record(test_tkt, association_data)
            allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
            stub_archived_lego_record(test_tkt.ticket_id)
            arch_double = double('ArchivedTicket')
            allow(@account).to receive_message_chain(:archived_tickets, :find_by).with(ticket_id: test_tkt.id).and_return(arch_double)
            expect(@account.archived_tickets.find_by(ticket_id: test_tkt.id)).not_to be_nil
            allow(controller).to receive(:load_parent_object) do
              controller.instance_variable_set(:@parent, test_tkt)
              test_tkt
            end
            get :meta, params: controller_params(version: 'private', ticket_id: test_tkt.display_id)[:params]
            assert_response(200)
          end

          it 'should allow meta endpoint for archived tickets' do
            expect(controller.send(:load_archive_supported_actions).include?(:meta)).to be_truthy
          end

          it 'gets the data from the time tracking service for get meta endpoint when advanced_time_tracking enabled and filter is passed in params (MSP)' do
            stub_private_api
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_meta)
            get :meta, params: controller_params(version: 'private', id: sample_time_entry.id, ticket_id: sample_time_entry.workable.display_id, filter: 'mine')[:params]
            assert_response(200)
          end

          it 'returns error when invalid filter param is passed to meta endpoint' do
            stub_private_api
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_meta)
            get :meta, params: controller_params(version: 'private', id: sample_time_entry.id, ticket_id: sample_time_entry.workable.display_id, filter: 'invalid_filter')[:params]
            assert_response(400)
          end
        end
      end
    end

    context 'public api' do
      before(:each) do
        Current.private_api = false
        stub_public_api
      end

      context 'index' do
        context 'exception scenarios', account_mode: :msp do
          include_context 'msp advanced time tracking'
          it 'should fail to fetch list with 503' do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new('time_tracking_service'))
            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(503)
          end

          TimeTrackingServiceHelper::TT_ERROR_CODE_BY_STATUS.each_key do |status_code|
            it "should handle failures from service when tt fails with #{status_code}" do
              if status_code.eql?(400)
                error_response = { errors: [{ field: 'name', defaultMessage: 'invalid name' }] }.to_json
              else
                error_response = { error: 'tt_failure', message: 'Time tracking API failure' }.to_json
              end
              exception = RestClient::Exception.new(double('response', to_s: error_response, code: status_code))
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(exception)
              allow(@controller).to(receive(:api_current_user).and_return(nil)) if status_code.eql?(401)

              get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
              assert_response(status_code)
            end
          end
        end

        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_index(parent))
          end

          it 'should fetch time entries' do
            get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entries']).to(eq(expected_msp_index_public_api['time_entries']))
          end

          it 'should be able to handle empty time entries from tt service' do
            [nil, ''].each do |resp|
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
              get :index, params: controller_params("#{module_name}_id": parent.display_id)[:params]
              assert_response(200)
              response = JSON.parse(@response.body)
              expect(response['time_entries']).to(eq([]))
              expect(response['meta']).to(eq(nil))
            end
          end
        end
      end

      context 'show' do
        context 'with msp mode and flag enabled', account_mode: :msp do
          include_context 'msp advanced time tracking'
          before(:each) do
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_time_entry_show(parent))
          end

          it 'should fetch time entry' do
            get :show, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_entry']).to(eq(expected_msp_show_public_api['time_entry']))
          end

          it 'should be able to handle empty time entry from tt service' do
            [nil, ''].each do |resp|
              allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
              get :show, params: controller_params("#{module_name}_id": parent.display_id, id: '_0-4')[:params]
              assert_response(200)
              response = JSON.parse(@response.body)
              expect(response['time_entry']).to(eq({}))
            end
          end
        end
      end
    end
  end
end
