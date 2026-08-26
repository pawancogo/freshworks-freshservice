require 'spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb')

RSpec.describe Support::TicketsController do
  include TicketHelper
  include GroupHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::AssetAssociationUtilSpecHelper

  setup :activate_authlogic

  before_all do
    @account = create_test_account
  end

  before(:each) do
    @request.host = @account.full_domain
    @request.env['HTTP_REFERER'] = 'sessions/new'
  end

  it "should not allow a user view tickets wwithout logging in" do
    get :index
    response.should redirect_to '/login'
  end

  describe "attach ci" do

    before(:each) do
      clear_requester_request_store_value
    end

    it "should list all ci's associated to a requester" do
      requester1 = add_new_user(@account,{})
      requester2 = add_new_user(@account,{})
      item1 = create_config_item({user_id: requester1.id, requester_id: requester1.id })
      item2 = create_config_item({user_id: requester2.id, requester_id: requester2.id })
      log_in(requester2)
      get :get_requester_cis
      expect(response).to be_successful
      response.body.should =~ /#{item2.name}/
      response.body.should_not =~ /#{item1.name}/
    end

    it "should list all ci's associated to a requester for mobile request" do
      requester1 = add_new_user(@account, {})
      requester2 = add_new_user(@account, {})
      item1 = create_config_item({user_id: requester1.id, requester_id: requester1.id })
      item2 = create_config_item({user_id: requester2.id, requester_id: requester2.id })
      log_in(requester2)
      get :get_requester_cis, params: { mobile_request: true }
      expect(response).to be_successful
      response.body.should =~ /#{item2.name}/
      response.body.should_not =~ /#{item1.name}/
      JSON.parse(response.body)[0]['human_display_id'].should be_eql item2.human_display_id
    end

    context "requester asset association" do
      before_all do
        @requester = add_new_user(@account, {})
        @item = create_config_item({user_id: @requester.id })
      end

      it 'should render default set of fields asset data when fields is not customized configuration' do
        log_in(@requester)
        get :get_requester_cis
        expect(response).to be_successful
        parsed_response = JSON.parse(response.body)
        parsed_response['assets'].should be_eql asset_default_fields_data(Cmdb::ConfigItem.where(id: [@item.id]))
      end

      it 'should render default set of fields asset data and labels when fields is not customized in field configuration' do
        log_in(@requester)
        get :get_requester_cis, params: { include_meta: true }
        expect(response).to be_successful
        parsed_response = JSON.parse(response.body)
        parsed_response['assets'].should be_eql asset_default_fields_data(Cmdb::ConfigItem.where(id: [@item.id]))
        parsed_response['meta']['labels'].should be_eql asset_fields_labels('ticket').map { |label| label.stringify_keys }
        parsed_response['meta']['total_count'].should be_eql 1
      end

      it 'should hide a asset when display_ids_to_exlude param is present' do
        log_in(@requester)
        asset_to_hide = create_config_item({user_id: @requester.id })
        get :get_requester_cis, params: { include_meta: true, display_ids_to_exclude: [asset_to_hide.display_id] }
        expect(response).to be_successful
        parsed_response = JSON.parse(response.body)
        parsed_response['assets'].should be_eql asset_default_fields_data(Cmdb::ConfigItem.where(id: [@item.id]))
        parsed_response['meta']['labels'].should be_eql asset_fields_labels('ticket').map { |label| label.stringify_keys }
        parsed_response['meta']['total_count'].should be_eql 1
      end
    end
  end

  describe "#search_assets_mobile" do

    let(:ci_name) { 'match_key' }

    after(:each) do
      # destroy logged in user session
      current_session = @account.user_sessions.find
      current_session.destroy if current_session
    end

    it 'should list config items as nmobile' do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      match_key = 'MYSEARCHTERM'
      ci1 = create_config_item(name: "#{ci_name}1", asset_tag: match_key,  ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id)
      get :search_assets_mobile, format: 'nmobile', params: { sSearch: match_key, iSortCol_0: 1, sSortDir_0: 'asc' }
      expect(response).to be_successful
      (JSON.parse(response.body)['results'][0]['id']).should be_eql ci1.id
      login_requester.destroy
      ci1.destroy
    end

    it 'should search by serial_number' do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      match_key = 'SER98745'
      hardware_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      ci = create_config_item(name: "#{ci_name}_1", level_field_attributes: {"serial_number_#{hardware_type_id}" => "#{match_key}"},  ci_type_id: hardware_type_id)
      get :search_assets_mobile, format: 'nmobile', params: { sSearch: match_key }
      expect(response).to be_successful
      JSON.parse(response.body)['results'][0]['name'].should be_eql ci.name
      login_requester.destroy
      ci.destroy
    end

    it 'should search by name of the asset' do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      ci = create_config_item(name: "#{ci_name}_search", ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
      get :search_assets_mobile, format: 'nmobile', params: { sSearch: "#{ci_name}_search" }
      expect(response).to be_successful
      JSON.parse(response.body)['results'][0]['name'].should be_eql ci.name
      login_requester.destroy
      ci.destroy
    end

    it 'should search by the asset tag' do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      match_key = '672SW19'
      ci = create_config_item(name: "#{ci_name}_search", asset_tag: "ASSET-#{match_key}", ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
      get :search_assets_mobile, format: 'nmobile', params: { sSearch: match_key }
      expect(response).to be_successful
      JSON.parse(response.body)['results'][0]['id'].should be_eql ci.id
      login_requester.destroy
      ci.destroy
    end

    it "should fail when search term is empty" do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      get :search_assets_mobile, format: 'nmobile'
      expect(response).to be_successful
      expect(JSON.parse(response.body)["errors"]).to be_eql("sSearch params can't be blank")

      login_requester.destroy
    end

    it "should not search inactive config items" do
      login_requester = add_new_user(@account, {})
      log_in(login_requester)
      match_key = "search_deleted_hardware"
      ci = create_config_item(name: "#{match_key}_search", asset_tag: "ASSET-#{match_key}", ci_type_id: @account.ci_types.find_by(label: 'Others').id)
      ci.deleted = true
      ci.save
      get :search_assets_mobile, format: 'nmobile', params: { sSearch: match_key }
      expect(response).to be_successful
      JSON.parse(response.body)['results'].should be_empty
      login_requester.destroy
      ci.destroy
    end
  end

end
