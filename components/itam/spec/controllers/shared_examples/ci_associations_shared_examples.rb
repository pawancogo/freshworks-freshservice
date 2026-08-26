# frozen_string_literal: true

RSpec.shared_examples 'associated_cis action behavior' do |entity_type, entity_id_param|
  context '#associated_cis' do
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      # Common setup for associated_cis method
      initialize_association_variables
      @entity = public_send("create_#{entity_type}")
      # Create some associations for the entity with different types
      create_itam_cmdb_requests(Itam::Cmdb::Request::ITEM_TYPE.keys, @entity, count: 11)
      # Generate response body with associated CIs
      @response_body = generate_response(@entity.cmdb_requests, user_ids: [@user.id], department_ids: [@department.id], location_ids: [@location.id])
      initialize_count_variables(@entity)
    end

    before(:each) do
      stub_list_config_items_channel_api(@response_body)
      @account.enable_itam_powered_from_device42!
    end

    describe 'positive cases' do
      it 'should return associated CIs with default pagination' do
        get :associated_cis, controller_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_count']).to eq(@cis_total_count)
        expect(response_body['meta']['per_page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
        expect(response_body['meta']['total_pages']).to eq(@cis_total_pages)
      end

      it 'should return associated CIs with both valid page and per_page parameters' do
        page = 1
        per_page = 10
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', page: page, per_page: per_page })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_count']).to eq(@cis_total_count)
        expect(response_body['meta']['per_page']).to eq(per_page)
        expect(response_body['meta']['total_pages']).to eq((@cis_total_count.to_f / per_page.to_f).ceil)
      end

      it 'should handle string page and per_page parameter correctly' do
        page = '1'
        per_page = '10'
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', page: page, per_page: per_page })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_count']).to eq(@cis_total_count)
        expect(response_body['meta']['per_page']).to eq(per_page.to_i)
        expect(response_body['meta']['total_pages']).to eq((@cis_total_count.to_f / per_page.to_f).ceil)
      end

      it 'should return associated CIs for association_type type cis' do
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES[:cis].map { |type| type.to_s.singularize.humanize }).to include(response_body['data'].first['category'])
        expect(response_body['data'].first['item_user_name']).to eq(@user.name)
        expect(response_body['data'].first['item_department_name']).to eq(@department.name)
        expect(response_body['data'].first['item_location_name']).to eq(@location.name)
        expect(response_body['data'].first['item_impact']).to eq('low')
      end

      it 'should return associated Services for association_type type services' do
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'services' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES[:services].map { |type| type.to_s.singularize.humanize }).to include(response_body['data'].first['category'])
        expect(response_body['data'].first['item_user_name']).to eq(@user.name)
        expect(response_body['data'].first['item_department_name']).to eq(@department.name)
        expect(response_body['data'].first['item_location_name']).to eq(@location.name)
      end
    end

    context 'negative cases' do
      describe 'for page parameter' do
        it 'should return error when page parameter is negative' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', page: -1 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
        end

        it 'should return error when page parameter is zero' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', page: 0 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
        end

        it 'should return error when page parameter is not a number' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', page: 'invalid' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
        end
      end

      describe 'for per_page parameter' do
        it 'should return error when per_page parameter is negative' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', per_page: -1 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], code: :invalid_value)])
        end

        it 'should return error when per_page parameter is zero' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', per_page: 0 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], code: :invalid_value)])
        end

        it 'should return error when per_page parameter is not a number' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', per_page: 'invalid' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], code: :invalid_value)])
        end

        it 'should return error when per_page parameter exceeds maximum limit' do
          get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis', per_page: 1001 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], code: :invalid_value)])
        end
      end

      it 'should return error when association_type parameter is invalid' do
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern('association_type', :not_included, list: Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.keys.join(','), code: :invalid_value)])
      end

      it 'should return error when association_type parameter is not present' do
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}" })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern('association_type', :not_included, list: Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.keys.join(','), code: :missing_field)])
      end

      it 'should return error when multiple parameters are invalid' do
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'invalid', page: -1, per_page: -1 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors.length).to eq(3)
        match_json([
          bad_request_error_pattern('association_type', :not_included, list: Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.keys.join(','), code: :invalid_value),
          bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value),
          bad_request_error_pattern('per_page', :per_page_invalid, max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], code: :invalid_value)
        ])
      end

      it 'should return error when Device42 API is unreachable' do
        allow_any_instance_of(Itam::AuthGateway::Device42Core::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
        get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis' })
        expect(response).to have_http_status(500)
        expect(JSON.parse(response.body)['message']).to eql('The response from Device42 is an empty hash, We\'re sorry, but something went wrong.')
      end
    end
  end

  Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.each do |association_type, categories|
    categories.each do |category|
      context "#associated_cis for #{association_type} with #{category} category items with invalid items" do
        before(:each) do
          initialize_association_variables
          @entity = public_send("create_#{entity_type}")
          create_itam_cmdb_requests([category], @entity, count: 1)
          @response_body = generate_response(@entity.cmdb_requests, user_ids: [@user.id], department_ids: [@department.id], location_ids: [@location.id])
          invalid_itam_cmdb_requests = create_itam_cmdb_requests(Itam::Cmdb::Request::ITEM_TYPE.except(category).keys, @entity, count: 1, item_id_from: 50)
          error_response = generate_error_response(invalid_itam_cmdb_requests.values.flatten)
          @response_body.merge!(error_response)
          initialize_count_variables(@entity)
        end

        before(:each) do
          stub_list_config_items_channel_api(@response_body)
        end

        describe 'positive cases' do
          it "should return associated #{association_type} with #{category} with invalid items" do
            get :associated_cis, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", association_type: association_type })
            expect(response).to have_http_status(207)
          end
        end
      end
    end
  end
end

RSpec.shared_examples 'disassociate action behavior' do |entity_type, entity_id_param|
  context '#disassociate' do

    before(:each) do
      @entity = send(entity_type)
    end

    let!(:cmdb_request) do
      create_itam_cmdb_requests([:devices], @entity, count: 1)
      response_body = generate_response(@entity.cmdb_requests)
      stub_list_config_items_channel_api(response_body)
      @entity.cmdb_requests.first
    end

    describe 'successful disassociation' do
      it 'should successfully disassociate CI from entity' do
        put :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: cmdb_request.id })
        expect(response).to have_http_status(204)
        expect(response.body).to be_empty
        expect(Itam::Cmdb::Request.find_by(id: cmdb_request.id)).to be_nil
      end
    end

    describe 'error scenarios' do
      it 'should return 400 when cmdb_request_id is missing' do
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}" })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern('itam_cmdb_request_id', :missing_field, code: :missing_field)])
      end

      it 'should return 400 when cmdb_request_id is invalid' do
        invalid_id = Time.now.to_i
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: invalid_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json(request_error_pattern(:invalid_id, id: invalid_id))
      end

      it 'should return 400 when cmdb_request_id belongs to different entity' do
        other_entity = send("create_#{entity_type}")
        create_itam_cmdb_requests([:devices], other_entity, count: 1)
        other_cmdb_request = other_entity.cmdb_requests.first
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: other_cmdb_request.id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json(request_error_pattern(:invalid_id, id: other_cmdb_request.id))
      end

      it 'should return 400 when cmdb_request_id is not a number' do
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: '123' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern('itam_cmdb_request_id', :datatype_mismatch, expected_data_type: 'Integer', prepend_msg: :input_received, given_data_type: String)])
      end

      it 'should return 403 when the item is not accessible' do
        create_itam_cmdb_requests([:devices], @entity, count: 1, item_id_from: 50)
        invalid_cmdb_request = @entity.cmdb_requests.first
        error_response = generate_error_response(@entity.cmdb_requests)
        stub_list_config_items_channel_api(error_response)
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: invalid_cmdb_request.id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:item_id, :invalid_item_id, {code: 'invalid_value'})])
      end

      it 'should return error when Device42 API is unreachable' do
        allow_any_instance_of(Itam::AuthGateway::Device42Core::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
        delete :disassociate, construct_params({ entity_id_param => @entity.display_id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: cmdb_request.id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:base, 'Parsed response is empty hash in the response, Something went wrong at D42', {code: 'invalid_value'})])
      end
    end
  end
end

RSpec.shared_examples 'Block new APIs if the itam_powered_from_device42 flag is disabled' do |entity_type, entity_id_param|
  context 'Block new APIs if the itam_powered_from_device42 flag is disabled' do

    before(:each) do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      @id = Time.now.to_i
    end

    it 'should return 404 for associate action' do
      put :associate, construct_params({ entity_id_param => @id, type: "itil_#{entity_type.to_s.pluralize}" }, { asset_ids: [@id] })
      expect(response).to have_http_status(404)
      expect(response.body).to be_empty
    end

    it 'should return 404 for associated-cis action' do
      get :associated_cis, controller_params({ entity_id_param => @id, type: "itil_#{entity_type.to_s.pluralize}", association_type: 'cis' })
      expect(response).to have_http_status(404)
      expect(response.body).to be_empty
    end

    it 'should return 404 for associate action' do
      put :disassociate, construct_params({ entity_id_param => @id, type: "itil_#{entity_type.to_s.pluralize}", itam_cmdb_request_id: @id })
      expect(response).to have_http_status(404)
      expect(response.body).to be_empty
    end
  end
end
