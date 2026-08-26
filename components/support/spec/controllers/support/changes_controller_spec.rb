require 'spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb')
describe Support::ChangesController do
  include TicketHelper
  include SpecConstants
  include APIAuthHelper
  include StateFlowHelper
  include Itil::RequesterGroupHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::AssetAssociationUtilSpecHelper
  include StateFlowsHelper

  setup :activate_authlogic

  describe '#process_user_emails' do
    before do
      @account.make_current
      allow(controller).to receive(:current_account).and_return(@account)
    end

    it 'splits valid emails when valid_emails returns a comma-separated string' do
      allow(controller).to receive(:valid_emails).with(@account, ['new@example.com']).and_return(
        valid_emails: 'new@example.com,another@example.com', dropped_emails: ''
      )

      result = controller.send(:process_user_emails, ['new@example.com'], [])
      expect(result).to eq(['new@example.com', 'another@example.com'])
    end

    it 'flattens valid emails when valid_emails returns an array' do
      allow(controller).to receive(:valid_emails).with(@account, ['new@example.com']).and_return(
        valid_emails: ['new@example.com'], dropped_emails: ''
      )

      result = controller.send(:process_user_emails, ['new@example.com'], [])
      expect(result).to eq(['new@example.com'])
    end

    it 'sets dropped emails from the valid_emails response' do
      allow(controller).to receive(:valid_emails).and_return(
        valid_emails: 'kept@example.com', dropped_emails: 'dropped@example.com'
      )

      controller.send(:process_user_emails, ['kept@example.com', 'dropped@example.com'], [])
      expect(controller.instance_variable_get(:@dropped_emails)).to eq('dropped@example.com')
    end
  end

  context "In-Valid - RFC disabled requesters" do
    before_all do
      @requester_group = add_requester_group(@account)
      requester_group_mappings = @requester_group.requester_group_mappings
      @user = User.find(requester_group_mappings.first.requester_id)
      @account.features.request_for_change.create
    end

    before(:each) do
      log_in(@user)
    end

    it "should display access denied while accessing changes list as he is not rfc enabled group requester" do
      get :index
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
    end

    it "should display access denied while accessing change details as he is not rfc enabled group requester" do
      @change = create_change({requester_id: @user.id})
      get :show, params: { :id => @change.display_id, :requester_id => @user.id }
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
    end

    it "should display access denied when new change is clicked as he is not rfc enabled group requester" do
      get :new
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
    end

    it "should display access denied when submit for a new change is triggered as he is not rfc enabled group requester" do
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :itil_change => portal_change_params(now) }
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
    end

  end

  context "When the requester is not logged in" do
    before_all do
      @requester_group = add_requester_group(@account)
      requester_group_mappings = @requester_group.requester_group_mappings
      @user = User.find(requester_group_mappings.first.requester_id)
      add_req_groups_for_rfc([@requester_group.id])
      @account.features.request_for_change.create
    end

    it "should not let you add cc in changes" do
      cc_email = Faker::Internet.email
      old_cc_emails = []
      Itil::ChangeConstants::MAX_EMAIL_COUNT.times{
        old_cc_emails << Faker::Internet.email
      }
      @change = create_change({requester_id: @user.id})
      change_cc_emails = { cc_emails: old_cc_emails, fwd_emails: [] }
      @change.cc_email.merge!(change_cc_emails)
      @change.save(validate: false)
      patch :add_people, params: { id: @change.display_id, itil_change: { cc_email: { cc_emails: cc_email } } }
      response.body.should be_eql("<html><body>You are being <a href=\"#{login_url}\">redirected</a>.</body></html>")
      flash[:notice].should eql "You must be logged in to access this page"
    end
  end

  context "Valid RFC enabled requesters" do
    before_all do
      @requester_group = add_requester_group(@account)
      @requester = add_new_user(@account)
      @dept = create_itil_department
      requester_group_mappings = @requester_group.requester_group_mappings
      @user = User.find(requester_group_mappings.first.requester_id)
      add_req_groups_for_rfc([@requester_group.id])
      @account.features.request_for_change.create
      @requester_field_options = HashWithIndifferentAccess.new({ 'meta': { 'visible_in_portal': true, 'editable_in_portal':true, 'required_in_portal':false }})
      @index_keys = %w(active? created_at display_id freshness human_display_id owner_id responder_name status_name subject status)
      ::Config.clear_cache_for(:change_asset_fields)
    end

    before(:each) do
      log_in(@user)
      clear_requester_request_store_value
    end

    it "should display empty changes list message in support portal if he is a group change_permission customer and has no changes" do
      get :index
      response.should render_template 'support/changes/index'
      response.body.should =~ /have any changes in current view/
    end

    it "should display the changes list in support portal if he is a group change_permission customer" do
      @change = create_change({requester_id: @user.id})
      get :index
      response.should render_template 'support/changes/index'
      response.body.should =~ /#{@change.subject}/
      response.body.should =~ /#{@change.display_id}/
    end

    it "should display the change details in support portal if he is a group change_permission customer" do
      @change = create_change({requester_id: @user.id})
      get :show, params: { :id => @change.display_id, :requester_id => @user.id }
      response.should render_template 'support/changes/show'
      response.body.should =~ /#{@change.subject}/
      response.body.should =~ /#{@change.display_id}/
    end

    it "should render create change form for valid requester" do
      get :new
      response.should render_template 'support/changes/new'
    end

    it "should display newly created change details upon create submit" do
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :itil_change => portal_change_params(now) }
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@account.itil_changes.find_by(subject: "New Change #{now}"))}\">redirected</a>.</body></html>")
    end

    it 'should display newly created change details upon create submit with default category' do
      now = (Time.now.to_f * 1000).to_i
      change_params = portal_change_params(now)
      change_params[:category] = 'Hardware'
      category_field = @account.change_fields.find_by(field_type: :default_category)
      category_field_options = category_field.field_options
      category_field.update(field_options: @requester_field_options)
      post :create, params: { itil_change: change_params }
      expect(@account.itil_changes.find_by(subject: "New Change #{now}").category).to be_eql('Hardware')
    ensure
      category_field.update(field_options: HashWithIndifferentAccess.new(category_field_options))
    end

    it "should be able to attach assets while creating a new change" do
      get :get_requester_cis
    end

    it "should be able to attach assets while creating a new change" do
      Itil::ChangeField.set_ci(@account.id, true, true)
      get :get_all_cis, params: { :search_term => 'Laptop' }
      Itil::ChangeField.set_ci(@account.id, false, false)
    end

    context 'if Itam powered D42 is enabled then associating cis using requestor portal' do
      let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
      let(:now) { (Time.now.to_f * 1000).to_i }
      let(:test_subject) { "New Change #{now}" }

      before_all do
        @account.enable_itam_powered_from_device42!
        @account.features.hardware_asset_management.create
      end

      before(:each) do
        log_in(@user)
        clear_requester_request_store_value
        stub_request(:get, url)
          .with(query: hash_including('page' => '1', 'per_page' => '1000'))
          .to_return(
            status: 200,
            body: {
              assets: [{ asset_id: 1 }, { asset_id: 2 }],
              businessapps: [{businessapp_id: 1}, {businessapp_id: 2}],
              devices: [{ device_id: 1 }, { device_id: 2 }],
              resources: [{ id: 1 }, { id: 2 }]
            }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end

      it 'creates change and associates CIs if asset_ids, device_ids, businessapp_ids and resource_ids are provided' do
        post :create, params: { itil_change: requester_portal_itam_association_attributes(now) }
        expect(response.body).to eq("<html><body>You are being <a href=\"#{support_change_url(@account.itil_changes.find_by(subject: test_subject))}\">redirected</a>.</body></html>")
        actual_pairs = @account.itil_changes.find_by(subject: test_subject).device42_cmdb_requests.map do |r|
          [r.item_id, r.item_type]
        end
        expect(actual_pairs).to match_array([[1, 1], [2, 1], [1, 2], [2, 2], [1, 3], [2, 3], [1, 4], [2, 4]])
      end

      it 'should create change and not associate ci when device_cmdb_request_attributes is nil' do
        post :create, params: {itil_change: requester_portal_itam_association_attributes(now, nil) }
        response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@account.itil_changes.find_by(subject: "New Change #{now}"))}\">redirected</a>.</body></html>")
        @account.itil_changes.find_by(subject: test_subject).device42_cmdb_requests.count.should be_zero
      end

      it 'should create change and not associate ci when device_cmdb_request_attributes is empty hash' do
        post :create, params: {itil_change: requester_portal_itam_association_attributes(now, requester_portal_itam_association_attributes(now, {})) }
        response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@account.itil_changes.find_by(subject: "New Change #{now}"))}\">redirected</a>.</body></html>")
        @account.itil_changes.find_by(subject: test_subject).device42_cmdb_requests.count.should be_zero
      end

      it 'should not allow associating asset when the itam service throws error during validation' do
        allow_any_instance_of(::Itil::CiAssociationsDelegator).to receive(:valid?).and_return(false)
        post :create, params: {itil_change: requester_portal_itam_association_attributes(now) }
        response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@account.itil_changes.find_by(subject: "New Change #{now}"))}\">redirected</a>.</body></html>")
        @account.itil_changes.find_by(subject: test_subject).device42_cmdb_requests.count.should be_zero
      end
    end

    context 'asset association search' do

      before_all do
        Itil::ChangeField.set_ci(@account.id, true, true)
        ::Config.clear_cache_for(:change_asset_fields)
      end

      before(:each) do
        clear_requester_request_store_value
      end

      it "should return success false when there is an exception in search" do
        requester = add_new_user(@account, {})
        asset = create_config_item({ requester_id: requester.id, asset_tag: @search_term })
        @search_term = asset.name
        log_in(requester)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise(StandardError.new("search failed"))
        get :get_all_cis, params: { search_term: @search_term }
        expect(response).to be_successful
        response.body.should =~ /\"success\":false/
      end

      it "should fail when ci search in portal is not enabled for search fields api" do
        Itil::ChangeField.set_ci(@account.id, false, false)
        get :get_all_cis, params: { search_term: "test" }
        expect(response).to be_successful
        response.body.should =~ /\"success\":false/
      end
    end

    it "should filter only unclosed changes in list view" do
      @change = create_change({requester_id: @user.id})
      get :filter, params: { :wf_change_filter => "my_unclosed", :wf_change_order => "created_at", :wf_change_order_type => "asc" }, :format => "js"
      response.body.should =~ /#{@change.subject}/
    end

    it "should filter only closed changes in list view" do
      @change = create_change({requester_id: @user.id})
      get :filter, params: { :wf_change_filter => "my_closed", :wf_change_order => "created_at", :wf_change_order_type => "asc" }, :format => "js"
      response.body.should =~ /have any changes in current view/
    end

    it "adds cc email" do
      cc_email = Faker::Internet.email
      @change = create_change({requester_id: @user.id})
      patch :add_people, params: { id: @change.display_id, itil_change: { cc_email: { cc_emails: cc_email } } }
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@change.display_id)}\">redirected</a>.</body></html>")
      flash[:notice].should eql "Email(s) successfully added to CC."
    end

    it "adds cc email fails when #{Itil::ChangeConstants::MAX_EMAIL_COUNT} cc emails exists already" do
      cc_email = Faker::Internet.email
      old_cc_emails = []
      Itil::ChangeConstants::MAX_EMAIL_COUNT.times{
        old_cc_emails << Faker::Internet.email
      }
      @change = create_change({requester_id: @user.id})
      change_cc_emails = { cc_emails: old_cc_emails, fwd_emails: [] }
      @change.cc_email.merge!(change_cc_emails)
      @change.save(validate: false)
      old_cc_emails << cc_email
      patch :add_people, params: { id: @change.display_id, itil_change: { cc_email: { cc_emails: old_cc_emails } } }
      response.body.should be_eql("<html><body>You are being <a href=\"#{support_change_url(@change.display_id)}\">redirected</a>.</body></html>")
      flash[:error].should eql I18n.t('change_cc_max_limit', size: Itil::ChangeConstants::MAX_EMAIL_COUNT)
    end

    it 'should send notification to assigned agent when toggle is on' do
      Sidekiq::Worker.clear_all
      agent = @account.agents.first.user
      @change = create_change({ requester_id: @user.id, owner_id: agent.id })
      Sidekiq::Testing.fake! do
        post :build_and_save_note, params: { id: @change.display_id, itil_note: { note_body: { body_html: 'Test Note' } } }
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        job.last['args'][0]['performable'].should include(agent.email)
      end
    end

    context 'when support v2 is enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end
      describe '#index' do
        it 'responds with index json' do
          2.times { create_change(requester_id: @user.id) }
          get :index, format: :json
          expect((parse_json(response)['changes']).first.keys).to match_array(@index_keys)
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  context "RFC enabled requesters with department filter" do

    before_all do
      @account.features.request_for_change.create
      @dept = create_itil_department
      @department_user = add_new_user(@account, { department_users_attributes: { department_id: [@dept.id] }, change_department_head: true } )
      @department_user1 = add_new_user(@account, { department_users_attributes: { department_id: [@dept.id] } } )
      @dept.add_members([@department_user.id, @department_user1.id])
      rfc_group = add_manual_requester_group(@account, { requester_id: [@department_user.id] } )
      add_req_groups_for_rfc([rfc_group.id])
    end

    it 'should list open changes based on department filter applied' do
      change = create_change( {requester_id: @department_user1.id, department_id: @dept.id } )
      log_in(@department_user)
      get :filter, params: { wf_change_filter: 'my_unclosed', wf_change_order: 'created_at', wf_change_order_type: 'asc', wf_change_dept_filter: "#{@dept.id}" },  format: 'js'
      response.body.should =~ /#{change.subject}/
    end

    it 'should list changes associated with user departments when department filter is ALL' do
      dept_change = create_change( {requester_id: @department_user1.id, department_id: @dept.id } )
      second_department = create_itil_department
      second_department.add_members([@department_user.id])
      change = create_change( {requester_id: @department_user.id, department_id: second_department.id } )
      log_in(@department_user)
      get :filter, params: { wf_change_filter: 'my_unclosed', wf_change_order: 'created_at', wf_change_order_type: 'asc', wf_change_dept_filter: "#{Support::ChangesHelper::REQUESTED_BY_ALL}" },  format: 'js'
      response.body.should =~ /#{change.subject}/
      response.body.should =~ /#{dept_change.subject}/
    end

    it 'should list changes created by user when department filter is requested by me' do
      change = create_change( {requester_id: @department_user.id } )
      dept_change = create_change( { requester_id: @department_user.id, department_id: @dept.id } )
      log_in(@department_user)
      get :filter, params: { wf_change_filter: 'all_changes', wf_change_order: 'created_at', wf_change_order_type: 'asc', wf_change_dept_filter: "#{Support::ChangesHelper::REQUESTED_BY_ME}" },  format: "js"
      response.body.should =~ /#{change.subject}/
      response.body.should =~ /#{dept_change.subject}/
    end
  end

  describe 'set_default_status' do
    before_all do
      @requester = add_new_user(@account)
      @state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
      @state_flow.update_attribute(:condition_data, [{"name" => "change_type", "value" => 5, "operator" => "is"}])
    end

    it 'set status to open when there is no active lifecycle present' do
      @state_flow.update_attribute(:status, StateMachine::StateFlow::STATES[:inactive])
      change = create_change(requester_id: @requester.id, change_type: @state_flow.condition_data.first['value'], state_flow_id: nil)
      change.update_attribute(:status, nil)
      expect(change.status).to eql(Itil::Change::OPEN)
      change.destroy
    end

    it 'should set status to open when there is no change made in lifecycle state list - default case' do
      @state_flow.update_attribute(:status, StateMachine::StateFlow::STATES[:active]) if @state_flow.status != 3
      change_type = @state_flow.condition_data.first['value']
      change = create_change(requester_id: @requester.id, change_type: change_type)
      change.update_attribute(:status, nil)
      expect(change.status).to eql(Itil::Change::OPEN)
      change.destroy
    end

    it 'set corresponding status when the lifecycle does not start with open' do
      @state_flow.update_attribute(:status, StateMachine::StateFlow::STATES[:active]) if @state_flow.status != 3
      @state_flow.update_attribute(:state_list, @state_flow.state_list.drop(1))
      change = create_change(requester_id: @requester.id, change_type: @state_flow.condition_data.first['value'], status: nil)
      change.update_attribute(:status, nil)
      expect(change.status).to eql(@state_flow.state_list.first)
      change.destroy
    end

    it 'should check if the status is set as chosen when the lifecycle is disabled' do
      @state_flow.update_attribute(:status, StateMachine::StateFlow::STATES[:inactive])
      change = create_change(requester_id: @requester.id, change_type: @state_flow.condition_data.first['value'], status: 3, state_flow_id: nil)
      change.save
      expect(change.status).to eql(Itil::Change::APPROVAL)
      change.destroy
    end
  end

  describe "Business Rule for mandate asset field" do
      def create_business_rule(option_params = {})
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        @business_rule = Account.current.business_rules.new
        @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
        @business_rule.description = Faker::Lorem.paragraph
        @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
        @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
        @business_rule.form_type = 3
        @business_rule.rule_data = option_params[:rule_data] || { action_data: { action: [{ name: ["config_item_ids"], property: "mandate" }] }, condition_data: { all: nil } }
        @business_rule.state = 3
        @business_rule.flags = 1
        @business_rule.rule_type = 3
        @business_rule.position = 1
        @business_rule.save!
      end

      before_all do
        @requester_group = add_requester_group(@account)
        requester_group_mappings = @requester_group.requester_group_mappings
        @user = User.find(requester_group_mappings.first.requester_id)
        add_req_groups_for_rfc([@requester_group.id])
        @account.features.request_for_change.create
        @index_keys = %w(active? created_at display_id freshness human_display_id owner_id responder_name status_name subject status)
        create_business_rule
      end

      it "should fail if params without assets fields Mandatory field" do
        now = (Time.now.to_f * 1000).to_i
        post :create, params: { itil_change: portal_change_params(now) }
        expect(response).not_to be_successful
      end

      def destroy_business_rule
        @business_rule.destroy if @business_rule
        Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
      end
  end

  context "RFC Requester portal" do
    before_all do
      @requester_group = add_requester_group(@account)
      requester_group_mappings = @requester_group.requester_group_mappings
      @user = User.find(requester_group_mappings.first.requester_id)
      add_req_groups_for_rfc([@requester_group.id])
      @account.features.request_for_change.create
      @index_keys = %w(active? created_at display_id freshness human_display_id owner_id responder_name status_name subject status)
    end

    before(:each) do
      log_in(@user)
    end

    def create_business_rule(option_params = {})
      Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
      @business_rule = Account.current.business_rules.new
      @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
      @business_rule.description = Faker::Lorem.paragraph
      @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
      @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:requester]
      @business_rule.form_type = BusinessRules::Constants::FORM_TYPE[:edit_form]
      @business_rule.rule_data = option_params[:rule_data] || { action_data: { action: [{ name: ["planned_start_date"], property: "mandate" }] }, condition_data: { all: nil } }
      @business_rule.state = BusinessRules::Constants::STATE[:active]
      @business_rule.flags = 1
      @business_rule.rule_type = BusinessRules::Constants::RULE_TYPE[:both]
      @business_rule.position = 1
      @business_rule.save!
    end

    def destroy_business_rule
      @business_rule.destroy if @business_rule
      Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
    end

    it "should update a change" do
      @change = create_change({requester_id: @user.id})
      test_subject = "updated subject 1234"
      put :update, params: { id: @change.display_id, itil_change: { subject: test_subject } }
      flash[:notice].should be_eql("The change has been updated.")
      updated_change = Itil::Change.find(@change.id)
      updated_change.subject.should be_eql(test_subject)
      @change.delete if @change.present?
    end

    it 'should not update a change due to internal exception' do
      @change = create_change({ requester_id: @user.id })
      test_subject = 'some val'
      allow_any_instance_of(Itil::Change).to receive(:update_itil_module_attributes).and_return(false)
      put :update, params: { id: @change.display_id, itil_change: { subject: test_subject } }
      @change.subject.should_not be_eql(test_subject)
    end

    it "should update a change - with no cmdb feature" do
      @change = create_change({requester_id: @user.id})
      test_subject = "updated subject 12345"
      @account.remove_feature(:cmdb)
      put :update, params: { id: @change.display_id, itil_change: { subject: test_subject } }
      flash[:notice].should be_eql("The change has been updated.")
      @account.add_feature(:cmdb)
      updated_change = Itil::Change.find(@change.id)
      updated_change.subject.should be_eql(test_subject)
      @change.delete if @change.present?
    end

    it "should show business rule violated" do
      @change = create_change({requester_id: @user.id})
      create_business_rule
      test_subject = "updated subject 1234"
      put :update, params: { id: @change.display_id , itil_change: { subject: test_subject } }
      expect(response).not_to be_successful
      destroy_business_rule
      @change.delete if @change.present?
    end

    it "should update with business rule applied" do
      @change = create_change({requester_id: @user.id})
      create_business_rule
      planned_start_date = @account.change_fields.where(name: "planned_start_date").first
      planned_start_date.update_column(:field_options, {"meta":{"visible_in_portal":true, "editable_in_portal":true, "required_in_portal":false}}.to_json)
      change_params = create_or_update_change_params
      change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
      change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
      put :update, params: { id: @change.display_id , itil_change: change_params }
      flash[:notice].should be_eql("The change has been updated.")
      destroy_business_rule
      @change.delete if @change.present?
    end

    it "should not update non editable field" do
      @change = create_change({requester_id: @user.id})
      planned_start_date = @account.change_fields.where(name: "planned_start_date").first
      planned_start_date.update_column(:field_options, {"meta":{"visible_in_portal":true, "editable_in_portal":false, "required_in_portal":false}}.to_json)
      change_params = create_or_update_change_params
      change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
      change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
      put :update, params: { id: @change.display_id , itil_change: change_params }
      updated_change = Itil::Change.find(@change.id)
      updated_change.planned_start_date.should be_nil
      @change.delete if @change.present?
    end

    it "should not update non visible field" do
      @change = create_change({requester_id: @user.id})
      planned_start_date = @account.change_fields.where(name: "planned_start_date").first
      planned_start_date.update_column(:field_options, {"meta":{"visible_in_portal":false, "editable_in_portal":false, "required_in_portal":false}}.to_json)
      change_params = create_or_update_change_params
      change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
      change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
      change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
      put :update, params: { id: @change.display_id , itil_change: change_params }
      updated_change = Itil::Change.find(@change.id)
      updated_change.planned_start_date.should be_nil
      @change.delete if @change.present?
    end

    it "should update custom text field" do
      @change = create_change({requester_id: @user.id})
      custom_text_field = create_custom_field("change", {field_type: "custom_text"})
      custom_text_field.update_column(:field_options, {"meta":{"visible_in_portal":true, "editable_in_portal":true, "required_in_portal":false}}.to_json)
      change_params = create_or_update_change_params
      change_params["custom_field_attributes"] = {custom_text_field.name => "some updated text"}
      put :update, params: { id: @change.display_id , itil_change: change_params }
      flash[:notice].should be_eql("The change has been updated.")
      column_name = custom_text_field.column_name
      change_cust_fields = Itil::ChangeCustField.where(change_id: @change.id)
      change_cust_field_value = change_cust_fields.pluck(column_name.to_sym)
      change_cust_field_value[0].should be_eql("some updated text")
      @change.delete if @change.present?
      custom_text_field.destroy if custom_text_field.present?
    end

    it "should redirect with error flash instead of 500 if there's any error in the change object" do
      custom_text_field = create_custom_field("change", { field_type: "custom_text" })
      custom_text_field.update(field_options: { 'meta' => { 'visible_in_portal' => true, 'editable_in_portal' => true, 'required_in_portal' => false } })
      add_state_flow(3)
      @state_flow.state_properties = { "field_lock_config": { "1": [custom_text_field.id] } }
      @state_flow.save
      @change = create_change({ requester_id: @user.id })
      @change.update(state_flow_id: @state_flow.id)
      change_params = create_or_update_change_params
      change_params["custom_field_attributes"] = { custom_text_field.name => Faker::Lorem.words }
      put :update, params: { id: @change.display_id, itil_change: change_params }
      expect(response.status).to eq(302)
      expect(flash[:error].to_json).to include(I18n.t("change_lifecycle.frozen_field_error",  field: custom_text_field.label ).humanize)
    end

    context 'with planned start and end date' do
      planned_fields = %w(planned_start_date planned_end_date)
      before_all do
        planned_fields.each do |field_name|
          field = @account.change_fields.where(name: field_name).first
          field[:field_options] = { meta: { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } }.to_json
          field.save(validate: false)
        end
      end

      it 'should fail to create change with ancient planned_start_date' do
        change_params = create_or_update_change_params
        change_params['planned_start_date_date'] = (Time.zone.today - 100.years).to_s
        change_params['planned_start_date_time'] = Time.zone.today.strftime('%I:%M%p')
        post :create, params: { itil_change: change_params }
        expect(flash[:error].to_json).to include('Planned start date')
      end

      it 'should fail to create change with ancient planned_end_date' do
        change_params = create_or_update_change_params
        change_params['planned_end_date_date'] = (Time.zone.today - 100.years).to_s
        change_params['planned_end_date_time'] = Time.zone.today.strftime('%I:%M%p')
        post :create, params: { itil_change: change_params }
        expect(flash[:error].to_json).to include('Planned end date')
      end

      it 'should fail to update change with ancient planned_end_date & planned_start_date' do
        @change = create_change({ requester_id: @user.id })
        change_params = {}
        change_params['planned_start_date_date'] = (Time.zone.today - 100.years).to_s
        change_params['planned_start_date_time'] = Time.zone.today.strftime('%I:%M%p')
        change_params['planned_end_date_date'] = (Time.zone.today - 99.years).to_s
        change_params['planned_end_date_time'] = Time.zone.today.strftime('%I:%M%p')
        put :update, params: { id: @change.display_id, itil_change: change_params }
        expect(flash[:error].to_json).to include('Planned end date')
        expect(flash[:error].to_json).to include('Planned start date')
      end
    end
  end

  describe 'attach ci' do

    context "requester asset association" do
      before_all do
        @requester = add_new_user(@account, {})
        @item = create_config_item({user_id: @requester.id })
        ::Config.clear_cache_for(:change_asset_fields)
      end

      before(:each) do
        clear_requester_request_store_value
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
        parsed_response['meta']['labels'].should be_eql asset_fields_labels('change').map { |label| label.stringify_keys }
        parsed_response['meta']['total_count'].should be_eql 1
      end

      it 'should hide a asset when display_ids_to_exlude param is present' do
        log_in(@requester)
        asset_to_hide = create_config_item({user_id: @requester.id })
        get :get_requester_cis, params: { include_meta: true, display_ids_to_exclude: [asset_to_hide.display_id] }
        expect(response).to be_successful
        parsed_response = JSON.parse(response.body)
        parsed_response['assets'].should be_eql asset_default_fields_data(Cmdb::ConfigItem.where(id: [@item.id]))
        parsed_response['meta']['labels'].should be_eql asset_fields_labels('change').map { |label| label.stringify_keys }
        parsed_response['meta']['total_count'].should be_eql 1
      end
    end
  end

  context 'ESM change requester portal cases' do

    before_all do
      @account.features.request_for_change.create
      Workspace.primary_workspace.make_current
      @requester_group = add_requester_group(@account)
      requester_group_mappings = @requester_group.requester_group_mappings
      @requester = User.find(requester_group_mappings.first.requester_id)
      @custom_field = create_custom_field("change", { field_type: "custom_number" })
      @custom_field.workspace_id = @account.workspaces.primary_workspace.display_id
      @custom_field.save!
      Workspace::WsFormFieldHelper.create_workspace_field_mapping(@custom_field)
      @workspace_field = @account.change_fields.find_by(field_type: 'default_workspace')
      if @workspace_field.blank?
        @workspace_field = @account.change_fields.new({
          name: 'workspace_id', label: 'Workspace', description: 'Default Workspace', field_type: 'default_workspace',
          required: true, required_for_closure: true, choices: [], position: 0
        })
        @workspace_field.workspace_id = nil
        @workspace_field.save!
      end
    end

    before(:each) do
      log_in(@requester)
    end

    it 'should test apply workspace for support v1' do
      patch :apply_workspace, params: {
        workspace_id: @account.workspaces.primary_workspace.display_id,
        subject: '',
        itil_change: {
          planned_start_date_date: nil
        },
        format: 'js'
      }
      expect(response).to be_successful
    end

    it 'should test apply workspace for support v2' do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      patch :apply_workspace, params: {
        workspace_id: @account.workspaces.primary_workspace.display_id,
        subject: '',
        itil_change: {
          planned_start_date_date: nil
        },
        format: 'js'
      }
      expect(response).to be_successful
    end
  end

  context 'sanitize_params and default_ws_id' do
    before_all do
      @account.features.request_for_change.create
      Workspace.primary_workspace.make_current
      @requester_group = add_requester_group(@account) unless defined?(@requester_group) && @requester_group
      requester_group_mappings = @requester_group.requester_group_mappings
      @requester = User.find(requester_group_mappings.first.requester_id)
    end

    before(:each) do
      log_in(@requester)
    end

    describe '#sanitize_params' do
      # spec_helper's before(:each) re-fetches Account; stub the same instance Thread.current[:account]
      # will use so branch coverage sees real eval of unless / return-if / detect / assignment lines.
      def account_for_sanitize
        ac = Account.fetch_by_id(@account.id)
        ac.make_current
        ac
      end

      context 'when multiple_portals_itsm_enabled? is false (single-portal)' do
        it 'returns early when workspace_id is present as string' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          ws_id = Account.current.workspaces.primary_workspace.display_id
          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: ws_id.to_s },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(ws_id)
        end

        it 'returns early when workspace_id is present as integer' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          ws_id = Account.current.workspaces.primary_workspace.display_id
          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: ws_id },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(ws_id)
        end

        it 'sets PRIMARY_WORKSPACE_DISPLAY_ID when workspace_id is blank' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: '' },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s).or eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        it 'sets PRIMARY_WORKSPACE_DISPLAY_ID when workspace_id key is omitted' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          post :create, params: {
            itil_change: { subject: 'Test Change' },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s).or eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        it 'runs single-portal branch with blank workspace via direct call' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          allow(controller).to receive(:params).and_return(
            { itil_change: { subject: 'Direct', workspace_id: '' } }.with_indifferent_access
          )
          controller.send(:sanitize_params)
          wid = controller.params[:itil_change][:workspace_id]
          expect(wid).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s).or eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        it 'runs early return when workspace_id is present via direct call' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          ws_id = Account.current.workspaces.primary_workspace.display_id
          allow(controller).to receive(:params).and_return(
            { itil_change: { subject: 'Direct', workspace_id: ws_id.to_s } }.with_indifferent_access
          )
          controller.send(:sanitize_params)
          expect(controller.params[:itil_change][:workspace_id]).to eq(ws_id.to_s)
        end
      end

      context 'when multiple_portals_itsm_enabled? is true (multi-portal)' do
        let(:portal) { Account.current.main_portal }
        let(:it_ws) { double('Workspace', display_id: 2) }

        it 'assigns default_ws_id from change_fields_from_cache when workspace_id is blank' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          ws_field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          allow(ac).to receive(:change_fields_from_cache).and_return([ws_field])
          allow(Portal).to receive(:current_or_main).and_return(portal)
          allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)

          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: '' },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(it_ws.display_id)
        end

        it 'detects workspace_id when earlier cache entries do not match' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          decoy = double('ChangeField', name: 'subject')
          ws_field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          allow(ac).to receive(:change_fields_from_cache).and_return([decoy, ws_field])
          allow(Portal).to receive(:current_or_main).and_return(portal)
          allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)

          post :create, params: {
            itil_change: { subject: 'Test Change' },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(it_ws.display_id)
        end

        it 'overwrites a present client workspace_id using default_ws_id' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          ws_field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          allow(ac).to receive(:change_fields_from_cache).and_return([ws_field])
          allow(Portal).to receive(:current_or_main).and_return(portal)
          allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)

          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: 999 },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(it_ws.display_id)
        end

        it 'runs multi-portal branch via direct call' do
          ac = account_for_sanitize
          allow(ac).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          ws_field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          allow(ac).to receive(:change_fields_from_cache).and_return([ws_field])
          allow(Portal).to receive(:current_or_main).and_return(portal)
          allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)

          allow(controller).to receive(:params).and_return(
            { itil_change: { subject: 'Direct', workspace_id: '999' } }.with_indifferent_access
          )
          controller.send(:sanitize_params)
          expect(controller.params[:itil_change][:workspace_id]).to eq(it_ws.display_id)
        end
      end
    end

    context 'when multiple_portals_itsm is enabled' do
      let(:portal) { @account.main_portal }
      let(:ws_field) do
        field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
        field
      end
      let(:it_ws) { double('Workspace', display_id: 2) }

      it 'returns early when workspace_id is present' do
        ws_id = @account.workspaces.primary_workspace.display_id
        post :create, params: {
          itil_change: { subject: 'Test Change', workspace_id: ws_id.to_s },
          format: 'html'
        }
        expect(controller.params[:itil_change][:workspace_id]).to eq(ws_id)
      end

      it 'sets PRIMARY_WORKSPACE_DISPLAY_ID when workspace_id is blank' do
        post :create, params: {
          itil_change: { subject: 'Test Change', workspace_id: '' },
          format: 'html'
        }
        expect(controller.params[:itil_change][:workspace_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s).or eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      context 'when multiple_portals_itsm_enabled? is enabled' do
        let(:portal) { @account.main_portal }
        let(:it_ws) { double('Workspace', display_id: 2) }

        before do
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          allow(Portal).to receive(:current_or_main).and_return(portal)
        end

        it 'calls default_ws_id with workspace_field from cache' do
          ws_field = double('ChangeField', name: 'workspace_id', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          allow(Account.current).to receive(:change_fields_from_cache).and_return([ws_field])
          allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)

          post :create, params: {
            itil_change: { subject: 'Test Change', workspace_id: '' },
            format: 'html'
          }
          expect(controller.params[:itil_change][:workspace_id]).to eq(it_ws.display_id)
        end
      end
    end

    describe '#default_ws_id' do
      let(:portal) { @account.main_portal }

      context 'when multiple_portals_itsm_enabled? is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        end

        it 'returns mode_based_workspace_id when show_ws_field is truthy' do
          ws_field = double('ChangeField', field_options: { meta: { visible_in_portal: true, editable_in_portal: true } })
          allow(Workspace).to receive(:mode_based_workspace_id).and_return(42)
          expect(controller.send(:default_ws_id, ws_field)).to eq(42)
        end

        it 'returns PRIMARY_WORKSPACE_DISPLAY_ID when show_ws_field is falsy' do
          ws_field = double('ChangeField', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } })
          expect(controller.send(:default_ws_id, ws_field)).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        it 'returns PRIMARY_WORKSPACE_DISPLAY_ID when meta is nil' do
          ws_field = double('ChangeField', field_options: {})
          expect(controller.send(:default_ws_id, ws_field)).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end
      end

      context 'when multiple_portals_itsm_enabled? is enabled' do
        before do
          allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          allow(Portal).to receive(:current_or_main).and_return(portal)
        end

        context 'when show_ws_field is false' do
          let(:ws_field) { double('ChangeField', field_options: { meta: { visible_in_portal: false, editable_in_portal: false } }) }

          it 'returns first_mapped_it_like_ws display_id when workspace exists' do
            it_ws = double('Workspace', display_id: 5)
            allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)
            expect(controller.send(:default_ws_id, ws_field)).to eq(5)
          end

          it 'returns nil when first_mapped_it_like_ws is nil' do
            allow(portal).to receive(:first_mapped_it_like_ws).and_return(nil)
            expect(controller.send(:default_ws_id, ws_field)).to be_nil
          end
        end

        context 'when show_ws_field is true and when only one it_like_workspace is mapped' do
          let(:ws_field) { double('ChangeField', field_options: { meta: { visible_in_portal: true, editable_in_portal: true } }) }

          it 'returns first_mapped_it_like_ws display_id' do
            it_ws = double('Workspace', display_id: 7)
            allow(portal).to receive(:it_like_workspaces_count).and_return(1)
            allow(portal).to receive(:first_mapped_it_like_ws).and_return(it_ws)
            expect(controller.send(:default_ws_id, ws_field)).to eq(7)
          end

          it 'returns nil when no it_like_workspace is mapped' do
            allow(portal).to receive(:it_like_workspaces_count).and_return(1)
            allow(portal).to receive(:first_mapped_it_like_ws).and_return(nil)
            expect(controller.send(:default_ws_id, ws_field)).to be_nil
          end
        end

        context 'when show_ws_field is true and more than one it_like_workspace is mapped' do
          let(:ws_field) { double('ChangeField', field_options: { meta: { visible_in_portal: true, editable_in_portal: true } }) }

          it 'returns mode_based_workspace_id' do
            allow(portal).to receive(:it_like_workspaces_count).and_return(3)
            allow(Workspace).to receive(:mode_based_workspace_id).and_return(99)
            expect(controller.send(:default_ws_id, ws_field)).to eq(99)
          end
        end
      end
    end
  end
end
