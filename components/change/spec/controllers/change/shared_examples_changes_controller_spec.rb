# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.shared_examples 'd42 collision detection specs' do
  context 'd42 cases' do
    before_all do
      Account.current.enable_itam_powered_from_device42!
      @device_type_d42_cmdb_request = {item_id: 1, item_type: 3}
      @device_type_ci_name = 'device-test'
      @d42_config_items_response = {resources: [{name: 'rescource 1', id: 1}, {name: 'rescource 2', id: 2}],
                                    assets: [{name: 'asset 1', asset_id: 1}, {name: 'asset 2', asset_id: 2}],
                                    businessapps: [{name: 'businessapp 1', businessapp_id: 1}, {name: 'businessapp 2', businessapp_id: 2}],
                                    devices: [{name: "#{@device_type_ci_name}", device_id: 1}, {name: 'device 2', device_id: 2}]}
    end
    after(:all) do
      Account.current.clear_itam_powered_from_device42!
    end

    context 'invalid cases' do
      it('should fail when CI ids and change_id are missing') do
        query_params = { planned_start_date: '2023-09-27T04:30:00Z', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
        get(:detect_collision, controller_params(query_params))
        assert_response(400)
        match_json([bad_request_error_pattern('change_id', :missing_field)])
      end

      it('should fail when both CI ids and change_id are present') do
        query_params = { change_id: 0, assets: '0,0,0', resources: '0.1,0.2', business_services: '0.3', devices: '0' , planned_start_date: '2023-09-27T04:30:00Z', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
        get(:detect_collision, controller_params(query_params))
        assert_response(400)
        expect(parsed_response['description']).to eq('Validation failed')
        expect(parsed_response['errors'].first).to eq({'field' => 'change_id', 'message' => 'Either change_id or ci_ids should be sent in the request', 'code' => 'invalid_value'})
        expect(parsed_response['errors'].last).to eq({'field' => 'ci_ids', 'message' => 'Either change_id or ci_ids should be sent in the request', 'code' => 'invalid_value'})
      end

      %w(details itam_service_new_page).each do |page|
        it("should fail in #{page} when start date is invalid") do
          query_params = collision_params(page, change.display_id, '2023-09-', '2023-09-28T04:30:00Z')
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_start_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
        end

        it("should fail in #{page} when end date is invalid") do
          query_params = collision_params(page, change.display_id, '2023-09-27T04:30:00Z', '2023-09-999')
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_end_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
        end

        it("should fail in #{page} when both start and end date are invalid") do
          query_params = collision_params(page, change.display_id, '2023-', '2023-09')
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_start_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
          expect(parsed_response['errors'].last).to eq({'field' => 'planned_end_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
        end

        it("should fail in #{page} when start and end date format is invalid") do
          query_params = collision_params(page, change.display_id, 'test', 'tester')
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_start_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
          expect(parsed_response['errors'].last).to eq({'field' => 'planned_end_date', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_date_params'})
        end
      end
    end

    context 'in details page' do
      context 'invalid cases' do
        it('should fail with planned_end_date missing') do
          query_params = { change_id: change.display_id, planned_start_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_end_date', 'message' => 'This field cannot be empty', 'code' => 'missing_field'})
        end

        it('should fail with planned_start_date missing') do
          query_params = { change_id: change.display_id, planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_start_date', 'message' => 'This field cannot be empty', 'code' => 'missing_field'})
        end

        it('should fail with invalid change_id') do
          query_params = { change_id: 0, planned_start_date: '2023-09-21T04:30:00Z', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'change_id', 'message' => 'invalid_value', 'code' => 'invalid_value'})
        end
      end

      it 'get empty CI collision when there are no CI assigned' do
        test_model = create_change(change_params)
        get(:detect_collision, controller_params(valid_collision_param(test_model)))
        assert_response(200)
        resp = parse_response(@response.body)
        expect(false).to(eq(resp['collision']))
        expect({}).to(eq(resp['result']))
      end

      it 'get CI collisions between changes' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: @d42_config_items_response.to_json))
        change1 = create_change(change_params)
        change1.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
        change1.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
        change1.save
        change1.device42_cmdb_requests.create(@device_type_d42_cmdb_request)

        change2 = create_change(change_params)
        change2.save
        change2.device42_cmdb_requests.create(@device_type_d42_cmdb_request)

        get(:detect_collision, controller_params({ change_id: change2.display_id,
                                                   planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
                                                   planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
                                                   type: 'CHANGE'
                                                 }))
        assert_response(200)
        resp = parse_response(@response.body)
        expect(true).to(eq(resp['collision']))
        expect({ @device_type_ci_name => [change1.display_id] }).to(eq(resp['result']))
      end
    end

    context 'in new page' do
      context 'invalid cases' do
        it('should fail with planned_end_date missing') do
          query_params = { assets: '1,2', planned_start_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_end_date', 'message' => 'This field cannot be empty', 'code' => 'missing_field'})
        end

        it('should fail with planned_start_date missing') do
          query_params = { assets: '1,2', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'planned_start_date', 'message' => 'This field cannot be empty', 'code' => 'missing_field'})
        end

        it 'should fail with invalid CI ids' do
          get(:detect_collision, controller_params({ resources: '0,0',
                                                     planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
                                                     planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
                                                     type: 'CHANGE'
                                                   }))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'resources', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value', 'nested_field' => 'resources.[0]'})
        end
      end

      it 'get CI collisions between changes' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: @d42_config_items_response.to_json))
        change_arr = []
        [1, 2, 3].each do
          change = create_change(change_params)
          change.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
          change.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
          change.save
          change.device42_cmdb_requests.create(@device_type_d42_cmdb_request)
          change_arr << change
        end

        get(:detect_collision, controller_params({ devices: '1,2',
                                                   planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
                                                   planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
                                                   type: 'CHANGE'
                                                 }))
        assert_response(200)
        resp = parse_response(@response.body)
        expect(true).to(eq(resp['collision']))
        expect({ @device_type_ci_name => change_arr.map(&:display_id) }).to(eq(resp['result']))
        expect(Itil::Change.find(change.id).cmdb_requests.first.id).to eq(change.device42_cmdb_requests.first.id)
      end

      it 'get empty CI collision when d42 return empty response for all CI types' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: {assets: [], resources: [], devices: [], businessapps: []}.to_json))
        get(:detect_collision, controller_params({ assets: '1,2',
                                                   planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
                                                   planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
                                                   type: 'CHANGE'
                                                 }))
        assert_response(200)
        resp = parse_response(@response.body)
        expect(false).to(eq(resp['collision']))
        expect({}).to(eq(resp['result']))
      end

      it 'should get valid collision CI when d42 return empty response for some CI type' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: {assets: [], devices: [{name: "#{@device_type_ci_name}", device_id: 1}, {name: 'device 2', device_id: 2}] }.to_json))
        change = create_change(change_params)
        change.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
        change.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
        change.save
        change.device42_cmdb_requests.create(@device_type_d42_cmdb_request)
        get(:detect_collision, controller_params({ devices: '1,2',
                                                   planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
                                                   planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
                                                   type: 'CHANGE'
                                                 }))
        assert_response(200)
        resp = parse_response(@response.body)
        expect(true).to(eq(resp['collision']))
        expect({ @device_type_ci_name => [change.display_id] }).to(eq(resp['result']))
      end
    end

    it 'should log error when there is error while connecting to d42' do
      allow_any_instance_of(Itam::AuthGateway::Device42Core::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
      change = create_change(change_params)
      change.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
      change.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
      change.save
      change.device42_cmdb_requests.create(@device_type_d42_cmdb_request)
      get(:detect_collision, controller_params(valid_collision_param(change)))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'ci_ids', 'message' => 'invalid_value', 'code' => 'invalid_value'})
    end

    it 'should log error when no CI exists with given ID' do
      allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: {'errors':[{category: 'devices', id: 1, code: 'invalid_value', msg: 'Devices with this id doesn\'t exist'}]}.to_json))
      change = create_change(change_params)
      change.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
      change.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
      change.save
      change.device42_cmdb_requests.create(@device_type_d42_cmdb_request)
      get(:detect_collision, controller_params(valid_collision_param(change)))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'ci_ids', 'message' => 'invalid_value', 'code' => 'invalid_value'})
    end
  end
end
