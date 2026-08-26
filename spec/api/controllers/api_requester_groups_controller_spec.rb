# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiRequesterGroupsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include JsonPattern
  include RequesterGroupsTestHelper
  include WorkspaceHelper
  include UsersHelper

  before { setup }
  def wrap_cname(params)
    { api_requester_group: params }
  end

  it "create requester group" do
    post(:create, construct_params({}, :name => Faker::Lorem.characters(number: 10), :description => Faker::Lorem.paragraph))
    assert_response(200)
    match_json(requester_group_pattern(Itil::RequesterGroup.last))
  end
  it "requester group creation without name" do
    post(:create, construct_params({}, :name => "", :description => Faker::Lorem.paragraph))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :blank)])
  end
  it "create requester group with invalid fields" do
    post(:create, construct_params({}, :id => 123, :name => "Sample Requester Group", :description => Faker::Lorem.paragraph))
    assert_response(400)
    match_json([bad_request_error_pattern("id", :invalid_field)])
  end
  it "create requester group with invalid field values" do
    post(:create, construct_params({}, :name => Faker::Lorem.characters(number: 300), :description => Faker::Lorem.paragraph))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :"Has 300 characters, it can have maximum of 255 characters")])
  end
  it "index" do
    manual_requester_group = add_manual_requester_group(@account)
    condition_requester_group = add_requester_group(@account)
    get(:index, controller_params(:per_page => 100, :page => 1))
    pattern = []
    patternArray = []
    Account.current.requester_groups.order(:name).all.each do |group|
      (pattern << requester_group_pattern(Itil::RequesterGroup.find(group.id)))
    end
    pattern.each { |p| (patternArray << p[:requester_group]) unless p.nil? }
    patternHash = {}
    patternHash["requester_groups"] = patternArray
    assert_response(200)
    match_json(patternHash.ordered!)
  end
  it "index with pagination" do
    3.times { add_manual_requester_group(@account) }
    3.times { add_requester_group(@account) }
    get(:index, controller_params(:per_page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)["requester_groups"].count == 2)).to be_truthy
    get(:index, controller_params(:per_page => 2, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)["requester_groups"].count == 2)).to be_truthy
    get(:index, controller_params(:per_page => 2, :page => 3))
    assert_response(200)
    expect((JSON.parse(response.body)["requester_groups"].count == 2)).to be_truthy
  end
  it 'load objects with invalid requester ids' do
    get :index, params: controller_params(requester_ids: 'a,b,c')[:params]
    assert_response(200)
    expect(parsed_response['requester_groups']).to be_empty
  end
  it 'load objects with valid requester ids' do
    requester_group = add_requester_group(@account)
    requester_ids = requester_group.requesters.ids.join(',') rescue ''
    get :index, params: controller_params(requester_ids: requester_ids)[:params]
    assert_response(200)
    expect(parsed_response['requester_groups'].first['id']).to be_eql(requester_group.id)
    expect(parsed_response['requester_groups'].first['name']).to be_eql(requester_group.name)
  end
  it 'load objects with valid ids using ids parameter' do
    requester_group1 = add_requester_group(@account)
    requester_group2 = add_manual_requester_group(@account)
    requester_group_ids = "#{requester_group1.id},#{requester_group2.id}"
    allow(Workspace).to receive(:current).and_return(@account.global_workspace_from_cache)
    get :index, params: controller_params(ids: requester_group_ids)[:params]
    assert_response(200)
    returned_ids = parsed_response['requester_groups'].map { |rg| rg['id'] }
    expect(returned_ids).to include(requester_group1.id, requester_group2.id)
    expect(parsed_response['requester_groups'].count).to eq(2)
  end
  it 'load objects with valid ids when Workspace.current is nil (private API)' do
    requester_group1 = add_requester_group(@account)
    requester_group2 = add_manual_requester_group(@account)
    requester_group_ids = "#{requester_group1.id},#{requester_group2.id}"
    allow(Workspace).to receive(:current).and_return(nil)
    get :index, params: controller_params(ids: requester_group_ids)[:params]
    assert_response(200)
    returned_ids = parsed_response['requester_groups'].map { |rg| rg['id'] }
    expect(returned_ids).to include(requester_group1.id, requester_group2.id)
    expect(parsed_response['requester_groups'].count).to eq(2)
  end
  it 'load objects with valid ids and order_by parameter when Workspace.current is set' do
    requester_group1 = add_requester_group(@account)
    requester_group2 = add_manual_requester_group(@account)
    requester_group_ids = "#{requester_group1.id},#{requester_group2.id}"
    allow(Workspace).to receive(:current).and_return(@account.global_workspace_from_cache)
    get :index, params: controller_params(ids: requester_group_ids, order_by: 'name')[:params]
    assert_response(200)
    returned_ids = parsed_response['requester_groups'].map { |rg| rg['id'] }
    expect(returned_ids).to include(requester_group1.id, requester_group2.id)
    expect(parsed_response['requester_groups'].count).to eq(2)
    # Verify ordering is applied
    names = parsed_response['requester_groups'].map { |rg| rg['name'] }
    expect(names).to eq(names.sort)
  end
  it 'load objects with valid ids and order_by parameter when Workspace.current is nil' do
    requester_group1 = add_requester_group(@account)
    requester_group2 = add_manual_requester_group(@account)
    requester_group_ids = "#{requester_group1.id},#{requester_group2.id}"
    allow(Workspace).to receive(:current).and_return(nil)
    get :index, params: controller_params(ids: requester_group_ids, order_by: 'name')[:params]
    assert_response(200)
    returned_ids = parsed_response['requester_groups'].map { |rg| rg['id'] }
    expect(returned_ids).to include(requester_group1.id, requester_group2.id)
    expect(parsed_response['requester_groups'].count).to eq(2)
    # Verify ordering is applied
    names = parsed_response['requester_groups'].map { |rg| rg['name'] }
    expect(names).to eq(names.sort)
  end
  it "requester group index exceeds limit" do
    get(:index, controller_params(:per_page => 101))
    assert_response(400)
    match_json([bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100)])
  end
  it "show manual requester group" do
    requester_group = add_manual_requester_group(@account)
    get(:show, construct_params(:id => requester_group.id))
    assert_response(200)
    match_json(requester_group_pattern(Itil::RequesterGroup.find(requester_group.id)))
  end
  it "show condition based requester group" do
    requester_group = add_requester_group(@account)
    get(:show, construct_params(:id => requester_group.id))
    assert_response(200)
    match_json(requester_group_pattern(Itil::RequesterGroup.find(requester_group.id)))
  end
  it "handle show request for invalid requester group" do
    get(:show, construct_params(:id => 200))
    assert_response(:missing)
    expect(response.body).to(eq(""))
  end
  it "handle show request for invalid requester group type" do
    get(:show, construct_params(:id => 'ab'))
    assert_response(:missing)
    expect(response.body).to(eq(""))
  end
  it "update manual requester group" do
    requester_group = add_manual_requester_group(@account)
    updated_name = Faker::Lorem.characters(number: 7)
    updated_description = Faker::Lorem.paragraph
    put(:update, construct_params({ :id => requester_group.id }, :name => updated_name, :description => updated_description))
    assert_response(200)
    match_json(requester_group_pattern({ :name => updated_name, :description => updated_description }, requester_group.reload))
  end
  it "handle update manual requester group with blank name" do
    requester_group = add_manual_requester_group(@account)
    put(:update, construct_params({ :id => requester_group.id }, :name => ""))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :blank)])
  end
  it "handle update manual requester group with additional field" do
    requester_group = add_manual_requester_group(@account)
    put(:update, construct_params({ :id => requester_group.id }, :name => Faker::Lorem.characters(number: 7), :id => 77))
    assert_response(400)
    match_json([bad_request_error_pattern("id", :invalid_field)])
  end
  it "handle update conditional requester group" do
    requester_group = add_requester_group(@account)
    put(:update, construct_params({ :id => requester_group.id }, :name => Faker::Lorem.characters(number: 7)))
    assert_response(400)
    match_json([bad_request_error_pattern("group_type", :only_manual_groups_can_be_updated)])
  end
  it "delete manual requester group" do
    requester_group = add_manual_requester_group(@account)
    delete(:destroy, construct_params(:id => requester_group.id))
    expect(@response.body).to(eq(""))
    assert_response(204)
    expect(Itil::RequesterGroup.find_by(:id => requester_group.id)).to(be_nil)
  end
  it "delete condition requester group" do
    requester_group = add_requester_group(@account)
    delete(:destroy, construct_params(:id => requester_group.id))
    expect(@response.body).to(eq(""))
    assert_response(204)
    expect(Itil::RequesterGroup.find_by(:id => requester_group.id)).to(be_nil)
  end
  it "delete group with invalid id" do
    delete(:destroy, construct_params(:id => (3000 + Random.rand(11))))
    expect(@response.body).to(eq(""))
    assert_response(:missing)
  end
  it "manual requster group list members" do
    requester = add_new_user(@account)
    manual_group = add_manual_requester_group(@account, :requester_id => ([requester.id]))
    get(:requesters, construct_params(:id => manual_group.id))
    assert_response(200)
    expect(JSON.parse(response.body).count.eql?(1)).to(eq(true))
    expect(JSON.parse(response.body)["requesters"].first["email"].eql?(requester.email)).to(eq(true))
  end
  it "conditional requester group list members" do
    requester_group = add_requester_group(@account)
    get(:requesters, construct_params(:id => requester_group.id))
    assert_response(200)
    expect(JSON.parse(response.body)["requesters"].count.eql?(2)).to(eq(true))
  end
  it "requester group paginate members" do
    requester = add_new_user(@account)
    requester1 = add_new_user(@account)
    manual_group = add_manual_requester_group(@account, :requester_id => ([requester.id, requester1.id]))
    get(:requesters, construct_params(:id => manual_group.id, :per_page => 1))
    assert_response(200)
    expect((JSON.parse(response.body).count == 1)).to be_truthy
  end
  it "manual requester group add member" do
    manual_group = add_manual_requester_group(@account)
    requester = add_new_user(@account)
    post(:add_requesters, construct_params(:id => manual_group.id, :member_id => requester.id))
    assert_response(200)
    get(:requesters, construct_params(:id => manual_group.id))
    assert_response(200)
    expect(JSON.parse(response.body)["requesters"].first["email"].eql?(requester.email)).to(eq(true))
    expect(JSON.parse(response.body).count.eql?(1)).to(eq(true))
  end
  it "handle manual requester group add invalid member or datatype" do
    manual_group = add_manual_requester_group(@account)
    post(:add_requesters, construct_params(:id => manual_group.id, :member_id => (4000 + Random.rand(11))))
    assert_response(400)
    match_json([bad_request_error_pattern("member_id", :requester_not_found)])
  end
  it "handle condition requester group add member" do
    requester_group = add_requester_group(@account)
    requester = add_new_user(@account)
    post(:add_requesters, construct_params(:id => requester_group.id, :member_id => requester.id))
    assert_response(400)
    match_json([bad_request_error_pattern("group_type", :only_manual_groups_can_be_updated)])
  end
  it "manual requester group remove member" do
    requester = add_new_user(@account)
    manual_group = add_manual_requester_group(@account, :requester_id => ([requester.id]))
    delete(:remove_requesters, construct_params(:id => manual_group.id, :member_id => requester.id))
    assert_response(204)
    get(:requesters, construct_params(:id => manual_group.id))
    expect(JSON.parse(response.body)["requesters"].empty?).to(eq(true))
  end
  it "handle manual requester group remove invalid member or datatype" do
    manual_group = add_manual_requester_group(@account)
    delete(:remove_requesters, construct_params(:id => manual_group.id, :member_id => (4000 + Random.rand(11))))
    assert_response(400)
    match_json([bad_request_error_pattern("member_id", :requester_not_found)])
  end
  it "handle condition requester group remove member" do
    requester_group = add_requester_group(@account)
    delete(:remove_requesters, construct_params(:id => requester_group.id, :member_id => @requester1.id))
    assert_response(400)
    match_json([bad_request_error_pattern("group_type", :only_manual_groups_can_be_updated)])
  end
  it "autocomplete" do
    requester_groups = @account.requester_groups.where("name like '%c%'")
    get :autocomplete, params: controller_params(q: 'c')[:params]
    expect(response).to have_http_status(:ok)
    expect(parsed_response['requester_groups'].count).to eq(requester_groups.count)
  end

  describe '#index' do
    let!(:requester_groups) { Array.new(3) { add_manual_requester_group(@account) } }

    context 'when pagination param is provided' do
      it 'returns paginated requester groups' do
        get :index, params: controller_params(per_page: 2)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_groups'].count).to eq(2)
      end

      it 'sets link header with additional query params' do
        get :index, params: controller_params(per_page: 2)[:params]
        expect(response).to have_http_status(:ok)
        expect(response.headers['Link']).to eq("<#{api_requester_groups_url}?per_page=2&page=2>; rel=\"next\"")
      end
    end

    context 'when order param is provided' do
      context 'when valid order_by is provided' do
        let(:requester_group_names) { @account.requester_groups.map(&:name) }
        let(:sorted_requester_groups_names) { requester_group_names.sort { |a, b| a.casecmp(b) } }

        it 'returns requester groups ordered by name' do
          get :index, params: controller_params(order_by: 'name')[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].map { |rg| rg['name'] }).to eq(sorted_requester_groups_names)
        end

        context 'when order type is provided' do
          it 'returns requester groups ordered by name in descending order' do
            get :index, params: controller_params(order_by: 'name', order_type: 'desc')[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].map { |rg| rg['name'] }).to eq(sorted_requester_groups_names.reverse)
          end
        end
      end

      context 'when invalid order is provided' do
        let(:invalid_order_param) { Faker::Lorem.word }

        it 'returns bad request error' do
          get :index, params: controller_params(order_by: invalid_order_param, order_type: invalid_order_param)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([
            bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(',')),
            bad_request_error_pattern('order_by', :not_included, list: RequesterGroupConstants::ORDER_BY_FIELDS.join(','))
          ])
        end
      end
    end

    context 'when workspace_id param is provided' do
      context 'when it is not an integer' do
        let(:workspace_id) { Faker::Lorem.word }

        it 'returns invalid' do
          get :index, params: controller_params(workspace_id: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'field' => 'workspace_id',
            'code' => 'invalid_value'
          ))
        end
      end

      context 'when it is not a valid workspace_id' do
        let(:workspace_id) { Faker::Number.number(digits: 10).to_i }

        it 'returns invalid' do
          get :index, params: controller_params(workspace_id: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'field' => 'workspace_id',
            'message' => "Workspace #{workspace_id} not allowed",
            'code' => 'invalid_value'
          ))
        end
      end

      context 'when it is a valid workspace_id' do
        let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

        it 'returns requester groups in the workspace' do
          existing_requester_group_count = @account.requester_groups.count
          get :index, params: controller_params(workspace_id: workspace_id)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(existing_requester_group_count)
        end
      end
    end

    it 'returns requester groups with workspace_id' do
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['requester_groups'].first['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    context 'privilege related cases' do
      it "returns access_denied for public api and user does not have 'view_contracts' permission" do
        allow(@controller).to receive(:privilege?).and_return(false)
        get :index, params: controller_params(per_page: 2)[:params]
        expect(response).to have_http_status(403)
      end

      it "returns 200 ok for private api and user does not have 'view_contracts' permission" do
        stub_private_api
        allow(@controller).to receive(:privilege?).and_return(false)
        get :index, params: controller_params(per_page: 2)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_groups'].count).to eq(2)
      ensure
        stub_public_api
      end
    end
  end

  describe '#show' do
    let(:requester_group) { add_manual_requester_group(@account) }

    it 'returns requester group with workspace_id' do
      get :show, params: construct_params(id: requester_group.id)[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['requester_group']['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '#create' do
    context 'when invalid workspace_id is provided' do
      let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }

      it 'returns bad request error' do
        post :create, params: construct_params(requester_group_params)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:workspace_id, :invalid_id, id: requester_group_params[:workspace_id])])
      end
    end

    context 'when valid workspace_id is provided' do
      let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

      it 'creates requester group' do
        post :create, params: construct_params(requester_group_params)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_group']['name']).to eq(requester_group_params[:name])
      end
    end

    context 'when no workspace_id is provided' do
      let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence } }

      it 'creates requester group and sets workspace_id to global workspace' do
        post :create, params: construct_params(requester_group_params)[:params]
        expect(response).to have_http_status(:ok)
        requester_group = @account.requester_groups.last
        expect(requester_group.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end
  end

  describe '#update' do
    let(:requester_group_params) { { name: Faker::Lorem.word, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
    let(:requester_group) { add_manual_requester_group(@account) }

    context 'when invalid workspace_id is provided' do
      it 'returns bad request error' do
        put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:workspace_id, :invalid_id, id: requester_group_params[:workspace_id])])
      end
    end
  end

  describe '#requesters' do
    let(:requester) { add_new_user(@account) }
    let(:requester_group) { add_manual_requester_group(@account, requester_id: [requester.id]) }

    it 'returns requester group members without belongs_to_workspace_ids' do
      get :requesters, params: construct_params(id: requester_group.id)[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['requesters'].first).not_to have_key('belongs_to_workspace_ids')
    end
  end

  describe '#autocomplete' do
    let!(:requester_groups) { Array.new(3) { add_manual_requester_group(@account) } }
    let(:search_term) { requester_groups.first.name }

    context 'when search term is provided' do
      it 'returns requester groups matching the search term' do
        get :autocomplete, params: controller_params(q: search_term)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_groups'].count).to eq(1)
        expect(parsed_response['requester_groups'].first['value']).to eq(search_term)
      end
    end

    context 'when workspace_id is provided' do
      context 'when they are not integer' do
        let(:workspace_id) { Faker::Lorem.word }

        it 'returns bad request error' do
          get :autocomplete, params: controller_params(workspace_id: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'code' => 'invalid_value',
            'field' => 'workspace_ids',
          ))
        end
      end

      context 'when they are not valid workspace ID' do
        let(:workspace_id) { Faker::Number.number(digits: 10).to_i }

        it 'returns bad request error' do
          get :autocomplete, params: controller_params(workspace_id: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'code' => 'invalid_value',
            'field' => 'workspace_ids',
          ))
        end
      end

      context 'when they are valid workspace ID' do
        let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

        it 'returns requester groups in the workspace' do
          get :autocomplete, params: controller_params(workspace_id: workspace_id, q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(1)
        end
      end
    end

    context 'when workspace_ids is provided' do
      context 'when they are not integer' do
        let(:workspace_id) { Faker::Lorem.word }

        it 'returns bad request error' do
          get :autocomplete, params: controller_params(workspace_ids: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'code' => 'invalid_value',
            'field' => 'workspace_ids',
          ))
        end
      end

      context 'when they are not valid workspace ID' do
        let(:workspace_id) { Faker::Number.number(digits: 10).to_i }

        it 'returns bad request error' do
          get :autocomplete, params: controller_params(workspace_ids: workspace_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include(hash_including(
            'code' => 'invalid_value',
            'field' => 'workspace_ids',
          ))
        end
      end

      context 'when they are valid workspace ID' do
        let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

        it 'returns requester groups in the workspace' do
          get :autocomplete, params: controller_params(workspace_ids: workspace_id, q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(1)
        end
      end
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

    describe '#autocomplete' do
      # High-entropy prefix so `q` does not substring-match workspace names (e.g. "Global")
      # and inflate results via msp_filtered_requester_groups' OR workspaces.name clause.
      let(:search_term) { "msp_api_rg_#{SecureRandom.hex(8)}" }
      let!(:global_requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, name_prefix: search_term) }
      let!(:requester_groups) { Array.new(1) { add_manual_requester_group(@account, workspace_id: primary_workspace.display_id, name_prefix: search_term) } }
      let!(:new_workspace_requester_groups) { Array.new(1) { add_manual_requester_group(@account, workspace_id: new_workspace.display_id, name_prefix: search_term) } }

      context 'when workspace_id is not provided', testID: '61761690' do
        it 'returns requester groups accross all workspaces' do
          get :autocomplete, params: controller_params(q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(3)
        end
      end

      context 'when msp_ws_multi_select flag is enabled' do
        before(:each) do
          @account.enable_msp_ws_multi_select!
        end

        after(:each) do
          @account.clear_msp_ws_multi_select!
        end

        context 'when searching by workspace name' do
          it 'returns requester groups that match the workspace name', testID: '61761674' do
            get :autocomplete, params: controller_params(q: primary_workspace.name)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].count).to eq(1)
          end

          context 'when the invalid workspace name is provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(q: Faker::Lorem.characters(number: 5))[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end

          context 'when workspace_id is provided' do
            it 'returns requester groups that match the workspace name' do
              get :autocomplete, params: controller_params(workspace_id: primary_workspace.display_id, q: primary_workspace.name)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(1)
            end
          end

          context 'when invalid workspace_id is provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(workspace_id: new_workspace.display_id, q: primary_workspace.name)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end

          context 'when multiple workspaces are provided', testID: %w(61761710 61761700 61761668) do
            # Use a deterministic name prefix so q matches exactly one group in the requested workspaces (CI-safe).
            let(:multi_workspace_search_term) { 'multi_ws_requester_group' }
            let!(:multi_workspace_requester_group) { add_manual_requester_group(@account, workspace_id: new_workspace.display_id, name_prefix: multi_workspace_search_term) }

            it 'returns requester groups from those workspaces that match the search term' do
              get :autocomplete, params: controller_params(workspace_id: "#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID},#{new_workspace.display_id}", q: multi_workspace_search_term)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(1)
            end
          end
        end
      end

      context 'when msp_ws_multi_select flag is disabled' do
        before(:each) do
          @account.clear_msp_ws_multi_select!
        end

        context 'when searching by workspace name' do
          it 'returns empty array' do
            get :autocomplete, params: controller_params(q: primary_workspace.name)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups']).to be_empty
          end

          context 'when the invalid workspace name is provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(q: Faker::Lorem.characters(number: 5))[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end

          context 'when workspace_id is provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(workspace_id: primary_workspace.display_id, q: primary_workspace.name)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end

          context 'when invalid workspace_id is provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(workspace_id: new_workspace.display_id, q: primary_workspace.name)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end

          context 'when multiple workspaces are provided' do
            it 'returns empty array' do
              get :autocomplete, params: controller_params(workspace_id: "#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID},#{new_workspace.display_id}", q: new_workspace.name)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups']).to be_empty
            end
          end
        end
      end

      context 'when workspace_id is provided' do
        context 'when search term is not provided' do
          it 'does not return any requester group' do
            get :autocomplete, params: controller_params(workspace_id: primary_workspace.display_id)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups']).to be_empty
          end
        end

        it 'returns requester groups from that workspace and global workspace' do
          get :autocomplete, params: controller_params(workspace_id: primary_workspace.display_id, q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(2)
        end

        it 'returns requester groups with workspace' do
          get :autocomplete, params: controller_params(workspace_id: "#{primary_workspace.display_id},#{new_workspace.display_id}", q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'][0]['workspace']).to eq({ 'id' => primary_workspace.display_id, 'logo_url' => primary_workspace.logo_url, 'name' => primary_workspace.name, 'state' => primary_workspace.state_name })
          expect(parsed_response['requester_groups'][1]['workspace']).to eq({ 'id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, 'logo_url' => @account.global_workspace_from_cache.logo_url, 'name' => Workspace.global_workspace_name, 'state' => @account.global_workspace_from_cache.state_name })
          expect(parsed_response['requester_groups'][2]['workspace']).to eq({ 'id' => new_workspace.display_id, 'logo_url' => new_workspace.logo_url, 'name' => new_workspace.name, 'state' => new_workspace.state_name })
        end
      end

      context 'when workspace_ids is provided' do
        context 'when search term is not provided' do
          it 'does not return any requester group' do
            get :autocomplete, params: controller_params(workspace_ids: primary_workspace.display_id)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups']).to be_empty
          end
        end

        it 'returns requester groups from that workspace and global workspace' do
          get :autocomplete, params: controller_params(workspace_ids: primary_workspace.display_id, q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(2)
        end

        it 'returns requester groups with workspace' do
          get :autocomplete, params: controller_params(workspace_ids: "#{primary_workspace.display_id},#{new_workspace.display_id}", q: search_term)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(3)
        end
      end

      context 'when msp_client_acl flag is enabled' do
        let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }

        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
          agent.make_current
          login_as(agent)
        end

        context 'when agent has access to no clients' do
          let(:agent) { add_agent(@account) }

          before do
            agent.user_roles.find_by(workspace_id: new_workspace.display_id)&.destroy
            agent.workspace_privileges.find_by(workspace_id: new_workspace.display_id)&.destroy
          end

          it 'returns no results' do
            get :autocomplete, params: controller_params(q: search_term)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups']).to be_empty
          end
        end

        context 'when agent has access to specific clients' do
          let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: new_workspace.display_id }] }) }

          context 'when workspace_ids is not provided' do
            it 'returns requester groups accross permissible workspaces' do
              get :autocomplete, params: controller_params(q: search_term)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(2)
            end
          end

          context 'when workspace_ids is provided' do
            it 'returns requester groups accross permissible workspaces' do
              get :autocomplete, params: controller_params(q: search_term, workspace_ids: "#{primary_workspace.display_id},#{new_workspace.display_id}")[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(2)
            end
          end
        end
      end

      context 'when msp_client_acl flag is disabled' do
        let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
        let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] }) }

        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(false)
          allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
          agent.make_current
          login_as(agent)
        end

        context 'when workspace_id is not provided' do
          it 'returns requester groups accross all workspaces' do
            get :autocomplete, params: controller_params(q: search_term)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].count).to eq(3)
          end
        end

        context 'when workspace_ids is provided' do
          it 'returns requester groups accross provided workspaces' do
            get :autocomplete, params: controller_params(q: search_term, workspace_ids: "#{primary_workspace.display_id},#{new_workspace.display_id}")[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].count).to eq(3)
          end
        end

        context 'when agent does not have access' do
          let(:agent2) { add_agent(@account) }

          before do
            agent2.make_current
            login_as(agent2)
          end

          it 'returns all requester groups' do
            get :autocomplete, params: controller_params(q: search_term, workspace_ids: "#{primary_workspace.display_id},#{new_workspace.display_id}")[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].count).to eq(3)
          end
        end
      end
    end

    describe '#index' do
      let!(:requester_groups) { Array.new(3) { add_manual_requester_group(@account, workspace_id: primary_workspace.display_id) } }
      let!(:requester_group_in_new_workspace) { add_manual_requester_group(@account, workspace_id: new_workspace.display_id) }

      it 'returns requester groups with workspace_id' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_groups'].first).to have_key('workspace_id')
      end

      context 'when workspace_id param is not provided' do
        it 'returns requester groups in the primary workspace' do
          existing_requester_group_count = primary_workspace.requester_groups.count
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_groups'].count).to eq(existing_requester_group_count)
        end
      end

      context 'when workspace_id param is provided' do
        context 'when it is not an integer' do
          let(:workspace_id) { Faker::Lorem.word }

          it 'returns invalid' do
            get :index, params: controller_params(workspace_id: workspace_id)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include(hash_including(
              'field' => 'workspace_id',
              'code' => 'invalid_value'
            ))
          end
        end

        context 'when it is not a valid workspace_id' do
          let(:workspace_id) { Faker::Number.number(digits: 10).to_i }

          it 'returns invalid' do
            get :index, params: controller_params(workspace_id: workspace_id)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include(hash_including(
              'field' => 'workspace_id',
              'message' => "Workspace #{workspace_id} not allowed",
              'code' => 'invalid_value'
            ))
          end
        end

        context 'when it is a valid workspace_id' do
          context 'when it is global workspace' do
            let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            it 'returns requester groups in the workspace' do
              existing_requester_group_count = @account.global_workspace_from_cache.requester_groups.count
              get :index, params: controller_params(workspace_id: workspace_id)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(existing_requester_group_count)
            end
          end

          context 'when it is not global workspace' do
            let(:workspace_id) { new_workspace.display_id }

            it 'returns requester groups in the workspace' do
              existing_requester_group_count = new_workspace.requester_groups.count
              get :index, params: controller_params(workspace_id: workspace_id)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['requester_groups'].count).to eq(existing_requester_group_count)
            end
          end
        end
      end
    end

    describe '#show' do
      let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      it 'returns requester group with workspace_id' do
        get :show, params: construct_params(id: requester_group.id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requester_group']['name']).to eq(requester_group.name)
        expect(parsed_response['requester_group']['workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      context 'when invalid requester group id is provided' do
        it 'returns not found error' do
          get :show, params: construct_params(id: Faker::Number.number(digits: 10).to_i)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    describe '#create' do
      context 'when invalid workspace_id is provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence, workspace_id: Faker::Number.number(digits: 10).to_i } }

        it 'returns bad request error' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:workspace_id, :invalid_id, id: requester_group_params[:workspace_id])])
        end
      end

      context 'when no workspace_id is provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence } }

        it 'creates requester group and sets workspace_id to primary workspace' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:ok)
          requester_group = @account.requester_groups.last
          expect(requester_group.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end
      end

      context 'when valid workspace_id is provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word, description: Faker::Lorem.sentence, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

        it 'creates requester group' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:ok)
          requester_group = @account.requester_groups.last
          expect(requester_group.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end

        context 'when name is already taken' do
          let(:requester_group) { add_manual_requester_group(@account) }

          it 'returns bad request error' do
            requester_group_params[:name] = requester_group.name
            post :create, params: construct_params(requester_group_params)[:params]
            expect(response).to have_http_status(:conflict)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:name, :"has already been taken")])
          end
        end
      end

      context 'when unpermitted params are provided' do
        let(:requester_group_params) { { 'invalid_param' => Faker::Lorem.word } }

        it 'returns bad request error' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', :invalid_field)])
        end
      end

      context 'when name is not provided' do
        let(:requester_group_params) { { description: Faker::Lorem.sentence } }

        it 'returns bad request error' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:name, :datatype_mismatch, code: :missing_field, expected_data_type: 'String')])
        end
      end
    end

    describe '#update' do
      let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      context 'when invalid workspace_id is provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word, workspace_id: Faker::Number.number(digits: 10).to_i } }

        it 'returns bad request error' do
          put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:workspace_id, :invalid_id, id: requester_group_params[:workspace_id])])
        end
      end

      context 'when a different valid workspace_id is provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

        it 'returns bad request error' do
          put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:workspace_id, :invalid_group_workspace_id_param, group_id: requester_group.id, ws_id: requester_group_params[:workspace_id])])
        end
      end

      context 'when valid params are provided' do
        let(:requester_group_params) { { name: Faker::Lorem.word } }

        it 'updates the requester group' do
          put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester_group']['name']).to eq(requester_group_params[:name])
        end

        context 'when name is already taken' do
          let(:existing_requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

          it 'returns bad request error' do
            requester_group_params[:name] = existing_requester_group.name
            put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
            expect(response).to have_http_status(:conflict)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:name, :"has already been taken")])
          end
        end
      end

      context 'when unpermitted params are provided' do
        let(:requester_group_params) { { 'invalid_param' => Faker::Lorem.word } }

        it 'returns bad request error' do
          put :update, params: construct_params({ id: requester_group.id }, requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', :invalid_field)])
        end
      end

      context 'when name is not provided' do
        let(:requester_group_params) { { description: Faker::Lorem.sentence } }

        it 'returns bad request error' do
          post :create, params: construct_params(requester_group_params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:name, :datatype_mismatch, code: :missing_field, expected_data_type: 'String')])
        end
      end
    end

    describe '#requesters' do
      let(:requester) { add_new_user(@account, {workspace_id: primary_workspace.display_id}) }
      let(:requester_group) { add_manual_requester_group(@account, requester_id: [requester.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      it 'returns requester group members with belongs_to_workspace_ids' do
        get :requesters, params: construct_params(id: requester_group.id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['requesters'][0]['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      end
    end

    describe '#destroy' do
      let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      it 'deletes the requester group' do
        delete :destroy, params: construct_params(id: requester_group.id)[:params]
        expect(response).to have_http_status(:no_content)
        expect(Itil::RequesterGroup.find_by(id: requester_group.id)).to be_nil
      end
    end

    describe '#add_requesters' do
      let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      let(:requester1) { add_new_user(@account, {workspace_id: new_workspace.display_id}) }
      let(:requester2) { add_new_user(@account, {workspace_id: primary_workspace.display_id}) }
      let(:agent) { add_test_esm_agent(@account) }

      context 'when requester is not part of the workspace' do
        it 'returns bad request error' do
          post :add_requesters, params: construct_params(id: requester_group.id, member_id: requester1.id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:member_id, :requester_not_found)])
        end

        context 'when requester group belongs to global workspace' do
          let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

          it 'adds the requester to the requester group' do
            post :add_requesters, params: construct_params(id: requester_group.id, member_id: requester1.id)[:params]
            expect(response).to have_http_status(:ok)
            expect(requester_group.requesters).to include(requester1)
          end
        end
      end

      context 'when requester is part of the workspace' do
        it 'adds the requester to the requester group' do
          post :add_requesters, params: construct_params(id: requester_group.id, member_id: requester2.id)[:params]
          expect(response).to have_http_status(:ok)
          expect(requester_group.requesters).to include(requester2)
        end
      end

      it 'should not add agent to the requester group' do
        post :add_requesters, params: construct_params(id: requester_group.id, member_id: agent.id)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:member_id, :requester_not_found)])
      end
    end

    describe '#remove_requesters' do
      let(:requester) { add_new_user(@account, {workspace_id: new_workspace.display_id}) }
      let(:requester_group) { add_manual_requester_group(@account, requester_id: [requester.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      context 'when requester is not part of the workspace' do
        it 'returns bad request error' do
          delete :remove_requesters, params: construct_params(id: requester_group.id, member_id: requester.id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:member_id, :requester_not_found)])
        end

        context 'when requester group belongs to global workspace' do
          let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

          it 'returns not found error' do
            delete :remove_requesters, params: construct_params(id: requester_group.id, member_id: requester.id)[:params]
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      context 'when requester is part of the workspace' do
        let(:requester) { add_new_user(@account, {workspace_id: primary_workspace.display_id}) }

        context 'when requester is not part of the requester group' do
          let(:requester_group) { add_manual_requester_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

          it 'returns not found error' do
            delete :remove_requesters, params: construct_params(id: requester_group.id, member_id: requester.id)[:params]
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when requester is part of the requester group' do
          it 'removes the requester from the requester group' do
            delete :remove_requesters, params: construct_params(id: requester_group.id, member_id: requester.id)[:params]
            expect(response).to have_http_status(:no_content)
            expect(requester_group.requesters).not_to include(requester)
          end
        end
      end
    end
  end
end
