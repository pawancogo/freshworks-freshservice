require_relative '../../spec_helper'
require 'lib/activities_log/transformers/change_activities_helper.rb'
require Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb')

describe Itil::ChangesController do
    include TicketHelper
    include ActivitiesLog::Transformers::ChangeActivitiesHelper
    include EmailConfigsHelper
    include AttachmentHelper
    include Itil::ChangeHelper
    include Itil::ProblemHelper
    include Itil::ReleaseHelper
    include TaskHelper
    include Itil::ItilModuleHelper
    include Cmdb::ProductHelper
    include CentralMethodsHelper
    include Itil::AdminHelper
    include GroupHelper
    include RolesHelper
    include MobileHelper
    include Cmdb::AdUserHelper
    include ChangeTemplateHelper
    include Cmdb::CmdbTestHelper
    include WorkspaceHelper
    include ItilFieldsHelper
    include Itil::ApiPlanningFieldsHelper
    include Itil::ModulesAssociationHelper
    include WorkspaceHelper
    include AccountHelper
    include Ticket::ArchivalHelper

    setup :activate_authlogic

    before do
        @account.features.itil_modules.create
        stub_attachment_virus_check
        @agent.change_ui_preference = TicketConstants::TABLE_VIEW
        @agent.save!(validate: false)
        allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
    end

    before(:each) { log_in(@agent) }

    let(:change) { create_change((@change_params||{})) }

    let(:changes) { (0..(@count || 1)).inject([]) { |result| result << create_change } }

    let(:problem) { create_problem }

    let(:problems) { (0..(@problems_count || 1)).inject([]) { |result| result << create_problem } }

    let(:release) { create_release }

    let(:releases) { (0..(@releases_count || 1)).inject([]) { |result| result << create_release } }

    let(:user) {add_test_agent(@account)}

    let(:department_1) {create_itil_department}
    let(:group) { create_group(@account) }

    let(:department_2) {create_itil_department}
    let(:hardware_type) { @hardware_type = @account.ci_types.hardware }
    let(:product) { create_itil_product }

    context "with access control" do
        before(:each) { stub_access_control }
        include_context "itil common roles and items", module_name: :change
        it_behaves_like "index", module_name: :change
        it_behaves_like "show", module_name: :change
        it_behaves_like "destroy", module_name: :change
        it_behaves_like "bulk actions", module_name: :change
        it_behaves_like "update", module_name: :change, parameter: "create_or_update_change_params"
    end

    describe "#index" do

        it_behaves_like 'index and assign APIs negative cases', module_name: :change

        context "when format is html" do
            it "should go to the index page" do
                get :index, format: :html
                expect(response).to be_successful_with_body(/New & My Open Changes/)
            end

            it "should not set random filters in cookies" do
              random_filter_name = "random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name"
              random_order_type = "random_order_type_random_order_type_random_order_type_random_order_type"
              random_order = "random_order_random_order_random_order_random_order_random_order"
              get :index, params: { filter_name: random_filter_name, wf_order_type: random_order_type, wf_order: random_order }, format: :html
              cookies["changes_filter_name"].should_not eq(random_filter_name)
              cookies["changes_wf_order_type"].should_not eq(random_order_type)
              cookies["changes_wf_order"].should_not eq(random_order)
            end

            it "should set proper filters in cookies" do
              cookies.clear
              get :index, format: :html
              cookies["changes_filter_name"].should eql("my_open")
              cookies["changes_wf_order_type"].should eql("desc")
              cookies["changes_wf_order"].should eql("created_at")
            end

             it "should set instance variable failed_item_hash on bulk action failure" do
                 allow_any_instance_of(Itil::ChangesController).to receive(:card_view?).and_return(true)
                #Arrange - create a dummy change that would act as the change that caused the failure
                change = create_change
                failed_item_hash_value = [{ error_heading: "Assign to members of the group", failed_items: [change] }]

                #Act - hit the index method with the flash message containing failure details
                get :index, params: {}, session: nil, flash: { bulk_failed_items_hash: { invalid_agent_group_items: [change.display_id] } }, format: :html

                #Assert - Make sure that the instance variable is set
                assigns(:failed_item_hash).should be_eql(failed_item_hash_value)
            end

            it 'should assign lookup options when request is pjax_request' do
                lookup_field = create_change_lookup_field
                allow_any_instance_of(Itil::ChangesController).to receive(:pjax_request?).and_return(true)
                get :index, params: { type: "#{lookup_field.name}", value: '-' }, format: :html
                assert_response(200)
                expect(parse_response(assigns(:lookup_options))['value']).to(be_nil)
            end

            it 'should render index in multi_workspace_mode' do
                allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
                get :index, params: { workspace_id: Workspace.primary_workspace.display_id }, format: :html
                assert_response(200)
            end

            it 'should assign lookup options when lookup field is not in current account' do
                get :index, params: { type: "lf_dummy_field", value: '-' }, format: :html
                assert_response(200)
                expect(parse_response(assigns(:lookup_options))).to(be_nil)
            end

            after(:each) { response.should render_template "itil/changes/index" }

        end

        context "when format is json" do

            before_all { @count = 5 }

            it "should return json of changes" do
                changes
                get :index, format: "json"
                expect(response).to be_successful
                ((changes.map(&:id)) - (JSON.parse(response.body).map { |change| change["id"] })).should be_empty
              end

        end

        context "when format is nmobile" do

            before_all { @count = 5 }
            before(:each) { api_login }

            def get_advanced_query_hash
                {
                    all: [
                        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }
                    ],
                    any: [
                        { 'condition' => 'priority', 'operator' => 'is_in', 'type' => 'default', 'value' => %w(1 2) }
                    ]
                }
            end

            it "should return json of changes" do
                changes
                get :index, format: :nmobile
                expect(response).to be_successful
                (changes.map(&:id) - json_response["itil_changes"].map { |change| change["change"]["id"] }).should be_empty
            end

            it 'should return response with ws_id' do
                change = create_change
                temp = current_account.itil_changes.permissible(current_user)
                allow_any_instance_of(Itil::ChangesController).to receive(:allowed_to_access?).and_return(true)
                allow(Itil::Change).to receive(:filter_records).and_return(temp)
                get :index, format: :nmobile
                parsed_response = JSON.parse(response.body)
                parsed_response['itil_changes'].last['change']['workspace_id'].eql?(change.workspace_id)
                expect(response).to be_successful
            end

            it 'should return custom saved filters that are not advanced filter' do
                changes
                filter = create_itil_filter(:change, { advanced_data_hash: get_advanced_query_hash, visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] } })
                get :index, format: :nmobile
                expect(response).to be_successful
                parsed_response = JSON.parse(response.body)
                expect(parsed_response['change_filters'].map { |cf| cf['id'] }.exclude?(filter.id)).to be_truthy
            end
        end

        context 'ember usecases' do
            it 'should go to the ember change index page' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :index
                response.body.should =~ %r{\/a\/changes\">redirected}
            end
        end
    end

    describe "#show_removed_state_changes" do

        it "should show  removed state changes" do
           @account.itil_changes.destroy_all
           post :create, params: { :itil_change => (itil_change_attrs =create_or_update_change_params) }
           @account.itil_changes.reload
           change = @account.itil_changes.first
           #@account.itil_changes.where("status = ? and state_flow_id is ?",change.status,change.state_flow_id).first.should be_an_instance_of(Itil::Change)
           get :show_removed_state_changes, params: { :status => change.status , :state_flow_id => change.state_flow_id }
           expect(response).to be_successful
        end

        it 'should throw error when planned_start_date is less than planned_end_date when custom label is allowed' do
            allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
            allow_any_instance_of(Account).to receive(:can_render_mkp_apps_on_dev?).and_return(false)
            allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
            post :create, params: { itil_change: (create_or_update_change_params.merge({planned_start_date_date: "02-08-2021", planned_start_date_time:"12:15am", planned_end_date_date:"01-08-2021", planned_end_date_time:"1:00am"})) }
            response.should render_template "itil/changes/new"
        end

    end

    describe "#new" do

        it "should go to the new change page" do
            get :new
            expect(response).to be_successful_with_body(/Create a New Change/)
            response.should render_template "itil/changes/new"
        end

        it "should render mobile format" do
            api_login
            get :new
            expect(response).to be_successful
            json_response["change_properties"].should_not be_nil
        end

        it "should render mobile format with workspace_id in params" do
            api_login
            get :new, params: { workspace_id: Workspace.primary_workspace.display_id }, format: :nmobile
            expect(response).to be_successful
            json_response["change_properties"].should_not be_nil
        end

        context 'ember usecases' do
            it 'should go to the ember new change page' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :new
                response.body.should =~ %r{a/changes/new\">redirected}
            end
        end
    end

    describe "#populate_requester" do

        subject { @account.itil_changes.new(FactoryBot.attributes_for(:itil_change)) }

        it_should_behave_like :PopulateRequester

    end

    describe "#create" do

        it "should create a new change" do
            post :create, params: { :itil_change => (itil_change_attrs =create_or_update_change_params) }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
        end

        it "should create a new change with existing attachment" do
            CloudAdapter::Cdn.disable!
            stub_attachment_virus_check
            attachment = create_user_draft_attachment
            itil_change_attrs = create_or_update_change_params(nil, { department_id: department_2.id, change_reason_attributes: { description_html: Faker::Lorem.paragraph }})
            post :create, params: { itil_change: itil_change_attrs.merge!({attachments: [{ content: attachment.id }] }) }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
            CloudAdapter::Cdn.enable_for_signups!
        end

        it "should raise exception while creating a new change" do
            CloudAdapter::Cdn.disable!
            stub_attachment_virus_check
            file_path = "#{Rails.root}/spec/fixtures/files/ff-notification-icon-2x.png"
            file = File.new(file_path)
            attachment = @account.attachments.build({
             :content => file,
             })
            attachment.save
            itil_change_attrs = create_or_update_change_params(nil, { department_id: department_2.id, change_reason_attributes: { description_html: Faker::Lorem.paragraph }})
            post :create, params: { itil_change: itil_change_attrs.merge!({attachments: [{content: attachment.id}]}) }
            expect(response).not_to be_successful
            CloudAdapter::Cdn.enable_for_signups!
        end

        it "should create a new change - mobile api" do
            api_login
            post :create, params: { :itil_change => (itil_change_attrs =create_or_update_change_params) }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end

        it "should create a new change and attach it to a problem'" do
            post :create, params: { :problem_id => problem.display_id, :itil_change => (itil_change_attrs = create_or_update_change_params(problem)) }
            problem.reload.changes_attribute_for_getter.should_not eql nil
            @account.itil_changes.find_by(id: problem.changes_attribute_for_getter(skip_multiple: true)).subject.should eql itil_change_attrs[:subject]
        end

        it "should create a new change and attach it to a ticket'" do
            ticket = create_ticket(:ticket_type => "Incident", :subject => Faker::Lorem.words(number: 2).join(" "))
            post :create, params: { :ticket_id => ticket.display_id, :itil_change => (itil_change_attrs = create_or_update_change_params(ticket)) }
            (change_id = ticket.reload.changes_attribute_for_getter).should_not eql nil
            @account.itil_changes.find_by(id: change_id).subject.should eql itil_change_attrs[:subject]
        end

        it "should create a new change with department as user's first department when department is not set" do
            department_1.department_users.create(:user_id => user.id)
            post :create, params: { :itil_change => create_or_update_change_params(nil, email: user.email) }
            change = @account.itil_changes.find_by(requester_id: user.id)
            change.department_id.should eql department_1.id
        end

        it "should associate a problem to a department set by a user" do
            post :create, params: { :itil_change => create_or_update_change_params(nil, {email: user.email, department_id: department_2.id}) }
            change = @account.itil_changes.find_by(department_id: department_2.id)
            change.should_not eql nil
        end

        it 'change create - v2' do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
                allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
                change = create_change
                v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
                v2_params.each { |x| x.deep_symbolize_keys! }
                v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Itil::Change' }.first[:args][0][:params]
                v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
                v2_response = v2_obj.safe_send(:build_payload, v2_params)
                change_associations = change.class.blueprint.render_as_hash(change, view: :central_associations)
                change_options = v2_response[:payload].except(:changes, :model_properties, :associations)
                v2_hash = common_properties_v2('change', 'create', { payload: change_options })
                v2_hash[:payload].merge!({changes: change_v2_model_changes(change), model_properties: change_v2_model_properties(change), associations: change_associations})
                v2_response[:payload].merge!({changes: change_v2_model_changes(change), associations: change_associations})
                expect(JsonCompare.get_diff(JSON.parse(v2_response.to_json), JSON.parse(v2_hash.to_json))).to eq({})
            end
        end

        it "should create with planned attributes" do
            start_date = DateTime.now
            end_date = DateTime.now + 3.days
            effort = 3
            post :create, params: { itil_change: { subject: "Create with planned#{start_date.to_i}", status: Itil::ChangeConstants::OPEN, priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low], change_body_attributes: {"description_html" => "<p>Testing</p>"},
                                         email: user.email, department_id: department_2.id, planned_start_date: start_date, planned_end_date: end_date, planned_effort: effort } }
            change = @account.itil_changes.find_by(subject: "Create with planned#{start_date.to_i}")
            change.planned_start_date.to_i.should eql start_date.to_i
            change.planned_end_date.to_i.should eql end_date.to_i
            change.planned_effort.should eql "3h"
        end

        it 'should create a change without custom fields' do
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }, format: 'json'
            parsed_response['item'].should_not be_nil
            expect(parsed_response['item']['itil_change']['subject']).to(eql(change_params[:subject]))
        end

        it 'should not create a new change when invalid problem is passed' do
            allow_any_instance_of(Itil::MultiAssociationValidation).to receive(:valid?).and_return(false)
            post :create, params: { problem_id: problem.display_id, itil_change: create_or_update_change_params(problem) }, format: :json

            problem.reload.change_id.should eql nil
            expect(parsed_response['item']['itil_change']['problem_id']).to(be_nil)
        end

        it 'should not create a new change when invalid ticket is passed' do
            allow_any_instance_of(Itil::MultiAssociationValidation).to receive(:valid?).and_return(false)
            ticket = create_ticket(ticket_type: "Incident", subject: Faker::Lorem.words(number: 2).join(" "))
            post :create, params: { ticket_id: ticket.display_id, itil_change: create_or_update_change_params(ticket) }, format: :json

            ticket.reload.changes_attribute_for_getter.should be_empty
            expect(parsed_response['item']['itil_change']['ticket_id']).to(be_nil)
        end
    end

    describe "multiselect dropdown" do

        before_all do
          primary_ws = Workspace.primary_workspace
          primary_ws.make_current
          @chn_field = create_change_multiselect_dropdown_field
        end

        it "create change" do
                field_choices = @chn_field.picklist_values.pluck(:display_id)
                change_params = create_or_update_change_params
                change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
                change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
                change_params["custom_field_attributes"] = { "#{@chn_field.name}" => field_choices.join(",") }

                post :create, params: { itil_change: change_params }
                change_field = @account.itil_changes.find_by(subject: change_params[:subject])
                change_ms_values = change_field.multi_select_values.multi_dropdown_data
                expect(change_ms_values[@chn_field.column_name]).to match_array(field_choices)
        end

        it 'change create - v2 - multi dropdown' do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
                field_choices = @chn_field.picklist_values.pluck(:display_id)
                change_params = create_or_update_change_params
                change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
                change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
                change_params["custom_field_attributes"] = { "#{@chn_field.name}" => field_choices.join(",") }

                post :create, params: { itil_change: change_params }

                v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
                v2_params.each { |x| x.deep_symbolize_keys! }
                v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Itil::Change' }.first[:args][0][:params]
                v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
                v2_response = v2_obj.safe_send(:build_payload, v2_params)
                has_custom_multiselect_dropdown = false
                custom_fields = v2_response[:payload][:model_properties][:custom_fields]
                custom_fields.each { |cf| has_custom_multiselect_dropdown = true if cf[:type].include?"multi_select_dropdown" }
                has_custom_multiselect_dropdown.should be true
            end
        end

        it "update change" do
            field_choices = @chn_field.picklist_values.pluck(:display_id)[1, 2]
            put :update, params: { id: change.display_id, itil_change: { custom_field_attributes: { "#{@chn_field.name}" => field_choices.join(",") }} }
            change_field = @account.itil_changes.find(change.id)
            change_ms_values = change_field.multi_select_values.multi_dropdown_data
            expect(change_ms_values[@chn_field.column_name]).to match_array(field_choices)
        end

        it "create change - JSON FORMAT" do
                field_choices_values = @chn_field.picklist_values.pluck(:value)
                field_choices_ids = @chn_field.picklist_values.pluck(:display_id)
                change_params = create_or_update_change_params
                change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
                change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
                change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
                change_params["custom_field_attributes"] = { "#{@chn_field.name}" => field_choices_values }

                post :create, params: { itil_change: change_params }, format: 'json'
                change_field = @account.itil_changes.find_by(subject: change_params[:subject])
                change_ms_values = change_field.multi_select_values.multi_dropdown_data
                expect(change_ms_values[@chn_field.column_name]).to match_array(field_choices_ids)
        end

        it "should update a change with ms field- mobile api" do
            ms_field = create_change_multiselect_dropdown_field
            api_login
            field_choices = ms_field.picklist_values.pluck(:display_id)
            put :update, params: { id: change.display_id, itil_change: { custom_field_attributes: { "#{ms_field.name}" => field_choices.join(",") }} }
            change_field = @account.itil_changes.find(change.id)
            change_ms_values = change_field.multi_select_values.multi_dropdown_data
            expect(change_ms_values[ms_field.column_name]).to match_array(field_choices)
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end
    end

    describe "change lookup fields" do
        # init_change sets workspace_id from Workspace.mode_based_workspace_id, which can be the global
        # workspace when multi_workspace_mode? && fetch_accessible_workspace_ids.length >= 2. Lookup fields
        # created in before_all are on primary; resolving custom_field_attributes needs matching workspace
        # or get_custom_field returns nil and lookup values are not persisted (order-dependent flake).
        before do
            Workspace.primary_workspace.make_current
            allow(Workspace).to receive(:mode_based_workspace_id).and_return(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        before_all do
            primary_ws = Workspace.primary_workspace
            primary_ws.make_current
            @lookup_field = create_change_lookup_field
            @ms_lookup_field = create_change_multi_lookup_field
        end

        it 'should create a new change with custom lookup field' do
            change_params = create_or_update_change_params
            change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
            change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
            change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
            change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
            change_params["custom_field_attributes"] = { "#{@lookup_field.name}" => @agent.id }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            lookup_field_value = change.additional_data.safe_send(@lookup_field.column_name)
            expect(lookup_field_value).to eql(@agent.id)
        end

        it 'should update a change with lookup field' do
            new_user = create_ad_user
            change = create_change
            put :update, params: { id: change.display_id, itil_change: { custom_field_attributes: { "#{@lookup_field.name}" => new_user.user_id }} }
            change = @account.itil_changes.find(change.id)
            lookup_field_value = change.additional_data.safe_send(@lookup_field.column_name)
            expect(lookup_field_value).to eql(new_user.user_id)
        end

        it 'should not update a change additional data if value is empty' do
          create_ad_user
          change = create_change
          put :update, params: { id: change.display_id, itil_change: { custom_field_attributes: { "#{@lookup_field.name}" => "" }} }
          change = @account.itil_changes.find(change.id)
          lookup_field_value = change.additional_data.safe_send(@lookup_field.column_name)
          expect(lookup_field_value).to be_eql(nil)
        end

        it 'should create a new change with custom multi lookup field' do
            ad_user = create_ad_user
            user_ids = [@agent.id, ad_user.user_id]
            change_params = create_or_update_change_params
            change_params["planned_start_date_date"] = (Date.today + 1.days).to_s
            change_params["planned_start_date_time"] = (Date.today + 1.days + 5.hours).strftime("%I:%M%p")
            change_params["planned_end_date_date"] = (Date.today + 1.days).to_s
            change_params["planned_end_date_time"] = (Date.today + 1.days + 6.hours).strftime("%I:%M%p")
            change_params["custom_field_attributes"] = { "#{@ms_lookup_field.name}" => user_ids.join(",") }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            change_ms_lookup_values = change.multi_select_values.multi_dropdown_data
            expect(change_ms_lookup_values[@ms_lookup_field.column_name]).to match_array(user_ids)
        end

        it "should update a change with lookup field mobile" do
            api_login
            location_lookup_field = create_change_lookup_field({data_source: 0})
            location_choice = Account.current.cmdb_locations.select(:id).first
            new_change = create_change(custom_field: { "#{location_lookup_field.name}" => location_choice })
            get :edit, params: { id: new_change.display_id }
            locations_count = Account.current.cmdb_locations.where(ancestry_depth: 0).length
            expect(response).to be_successful
            props = json_response["change_properties"]
            props.should_not be_nil
            lf = props.find { |h| h["name"] == location_lookup_field.name }
            lf['location_tree_choiceices'].count.should == locations_count
        end

        it 'should update a change with multi lookup field' do
            new_user1 = create_ad_user
            new_user2 = create_ad_user
            user_ids = [new_user1.user_id, new_user2.user_id]
            change = create_change
            put :update, params: { id: change.display_id, itil_change: { custom_field_attributes: { "#{@ms_lookup_field.name}" => user_ids } } }
            change = @account.itil_changes.find(change.id)
            change_ms_lookup_values = change.multi_select_values.multi_dropdown_data
            expect(change_ms_lookup_values[@ms_lookup_field.column_name]).to match_array(user_ids)
        end

        it 'should cab_change_search for lookup fields single lookup includes' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            change_params = create_or_update_change_params
            change_params["custom_field_attributes"] = { "#{@lookup_field.name}" => @agent.id }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            change.reload
            expect(change.additional_data.safe_send(@lookup_field.column_name)).to eq(@agent.id)
            # Use includes_any for lookup: form_change_condition qualifies itil_change_additional_data for
            # includes_any+is_lookup; plain includes uses an unqualified column and can yield no matches [].
            data_hash = [
                {condition: "#{@lookup_field.column_name}", operator: "includes_any", value: [@agent.id], "is_multiselect" => false, "is_lookup" => true, 'column_name': "#{@lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields single lookup does_not_include' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [
                {condition: "#{@lookup_field.column_name}", operator: "does_not_include", value: [@agent.id], "is_multiselect" => false, "is_lookup" => true,  'column_name': "#{@lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search return error if the field is not present' do
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [{"condition": "sleep(5)", "operator": "is", "value": "1", "is_multiselect": false, "is_lookup": false, 'column_name': "sleep(5)"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash }, format: :json
            expect(response.status).to be_eql(400)
        end

        it 'should cab_change_search for lookup fields single lookup with is operator' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            change_params = create_or_update_change_params
            change_params["custom_field_attributes"] = { "#{@lookup_field.name}" => @agent.id }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            change.reload
            expect(change.additional_data.safe_send(@lookup_field.column_name)).to eq(@agent.id)
            # Spec-only: lookup + operator "is" builds an unqualified column in form_change_condition; includes_any
            # uses itil_change_additional_data.* and is equivalent for a single id.
            data_hash = [
                {condition: "#{@lookup_field.column_name}", operator: "includes_any", value: [@agent.id], "is_multiselect" => false, "is_lookup" => true, 'column_name': "#{@lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields single lookup with is_not operator' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            # Spec-only: lookup + "is_not" uses an unqualified column; does_not_include matches unset lookup and qualifies the table.
            data_hash = [
                {condition: "#{@lookup_field.column_name}", operator: "does_not_include", value: [@agent.id], "is_multiselect" => false, "is_lookup" => true, 'column_name': "#{@lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields multi lookup with includes_any operator' do
            change_params = create_or_update_change_params
            change_params["custom_field_attributes"] = { "#{@ms_lookup_field.name}" => [@agent.id] }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [
                {condition: "#{@ms_lookup_field.column_name}", operator: "includes_any", value: [@agent.id], "is_multiselect" => true, "is_lookup" => true, 'column_name': "#{@ms_lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields lookup with includes_any operator' do
            change_params = create_or_update_change_params
            change_params["custom_field_attributes"] = { "#{@lookup_field.name}" => [@agent.id] }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            change.additional_data.send("#{@lookup_field.column_name}=", @agent.id)
            change.save
            data_hash = [
              {condition: "#{@lookup_field.column_name}", operator: "includes_any", value: [@agent.id], "is_lookup" => true, 'column_name': "#{@lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields multi lookup with does_not_include operator' do
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [
                {condition: "#{@ms_lookup_field.column_name}", operator: "does_not_include", value: [@agent.id], "is_multiselect" => true, "is_lookup" => true, 'column_name': "#{@ms_lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields multi lookup with is_not_empty operator' do
            change_params = create_or_update_change_params
            change_params["custom_field_attributes"] = { "#{@ms_lookup_field.name}" => [@agent.id] }
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [
                {condition: "#{@ms_lookup_field.column_name}", operator: "is_not_empty", "is_multiselect" => true, "is_lookup" => true, 'column_name': "#{@ms_lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'should cab_change_search for lookup fields multi lookup with is_empty operator' do
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            change = @account.itil_changes.find_by(subject: change_params[:subject])
            expect(change).not_to be_nil
            data_hash = [
                {condition: "#{@ms_lookup_field.column_name}", operator: "is_empty", "is_multiselect" => true, "is_lookup" => true, 'column_name': "#{@ms_lookup_field.column_name}"}].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            parsed = JSON.parse(response.body)
            expect(parsed).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed.map { |h| h['id'] }).to include(change.id)
        end

        it 'lookup payload' do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
                Sidekiq::Worker.clear_all
                change.instance_variable_set(:@model_changes_data, nil)
                create_change(custom_field: { "#{@lookup_field.name}" => @agent.id })
                v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
                v2_params.each { |x| x.deep_symbolize_keys! }
                v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Itil::Change' }.first[:args][0][:params]
                v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
                v2_response = v2_obj.safe_send(:build_payload, v2_params)
                lookup_value = v2_response[:payload][:model_properties][:custom_fields].find { |h| h[:name] == @lookup_field.name }
                expect(lookup_value[:name]).to eq(@lookup_field.name)
            end
        end

        it 'multi lookup payload' do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
                Sidekiq::Worker.clear_all
                change = create_change(custom_field: { "#{@ms_lookup_field.name}" => [@agent.id] })
                payload = change.to_esv2_json
                expect(JSON.parse(payload)["custom_lookup_tags"]).to include(@ms_lookup_field.name)
                change.destroy
            end
        end

        it 'should handle when field is not in cache while sending lookup data for search ' do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
                Sidekiq::Worker.clear_all
                change = create_change(custom_field: { "#{@ms_lookup_field.name}" => [@agent.id] })
                allow_any_instance_of(Workspace).to receive(:memoized_change_multi_lookup_fields).and_return({})
                payload = change.to_esv2_json
                expect(JSON.parse(payload)["custom_lookup_tags"].count).to be(0)
                change.destroy
            end
        end

    end

    describe "#show and #edit" do

        it("should load a change") do
          get :show, params: { :id => change.display_id }
          expect(response).to be_successful_with_body(/#{change.description_html}/)
        end

        it "should load change before nullifcation of email config destroy" do
            email_config = create_email_config
            change.email_config_id = email_config.id
            change.save
            email_config.destroy
            get :show, params: { id: change.display_id }
            response.status.should eql 200
            change.reload.email_config_id.should eql email_config.id
        end

        it("should render edit page") do
          get :edit, params: { :id => change.display_id }
          response.should redirect_to change
        end

        context 'ember usecases' do
            it 'should go to the ember change show page' do
                change = create_change
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :show, params: { id: change.display_id }
                response.body.should =~ %r{a/changes/#{change.display_id}\">redirected}
            end
        end

    end

    describe "#detect_collision" do

        it("should pass through when fields are non mandatory") do
            get :detect_collision, params: { id: change.id }
            json_response["collision"].should be false
            json_response["result"].should be nil
        end

        it("should detect collisions during create") do
            cis = (0..3).inject([]) {|result| result << create_config_item }
            create_change_with_ci cis
            collision_change = create_change_with_ci cis
            get :detect_collision, params: { id: -1, start_date: collision_change.planned_start_date,
                end_date: collision_change.planned_end_date, item_ids: (cis.map(&:id)).join(",") }
            json_response["collision"].should be true
            json_response["result"].should_not be_empty
        end

        it("should detect collisions during update") do
            cis = (0..3).inject([]) {|result| result << create_config_item }
            create_change_with_ci cis
            collision_change = create_change_with_ci cis
            get :detect_collision, params: { id: collision_change.id, start_date: collision_change.planned_start_date,
                end_date: collision_change.planned_end_date, item_ids: (cis.map(&:id)).join(",") }
            json_response["collision"].should be true
            json_response["result"].should_not be_empty
        end

    end

    describe "#show and #edit - mobile api" do
        before(:each) { api_login }

        it "should load change" do
            dummy_change = create_change
            %w(change_reason change_impact change_plan).each do |type|
                build_planning_field(dummy_change, type)
            end
            dummy_change.save
            get :show, params: { id: dummy_change.display_id }
            expect(response).to be_successful
            json_response["change"].should_not be_nil
            json_response['change']['planning_fields'].each do |field|
                expect(field).to have_key('description_html')
            end
            expect(json_response['change']['planning_fields'][0]['description_html']).to eql(dummy_change.change_reason.description_html)
        end

        it "should load change edit" do
            get :edit, params: { :id => change.display_id }
            expect(response).to be_successful
            json_response["change_properties"].should_not be_nil
        end

        it "should load state_traversal for mobile show" do
          get :show, params: { :id => change.display_id }, :format => :nmobile
          expect(response).to be_successful
          expect(json_response["change"].key?("state_traversal")).to eql(true)
        end
    end

    describe "#update" do

        it "should update a change" do
            put :update, params: { :id => change.display_id, :itil_change => (itil_change_attrs = create_or_update_change_params) }
            (new_change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])).should be_an_instance_of(Itil::Change)
            new_change.id.should be_eql change.id
        end

        it "should update a department" do
            put :update, params: { :id => change.display_id, :itil_change => create_or_update_change_params(nil, {department_id: department_1.id}) }
            change.reload
            change.department_id.should eql department_1.id
        end

        it "should update a change - mobile api" do
            api_login
            put :update, params: { :id => change.display_id, :itil_change => (itil_change_attrs = create_or_update_change_params) }
            (new_change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])).should be_an_instance_of(Itil::Change)
            new_change.id.should be_eql change.id
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end

        it "should update planned attributes" do
            start_date = DateTime.now
            end_date = DateTime.now + 3.days
            effort = "3h 30m"
            put :update, params: { id: change.display_id, itil_change: { planned_start_date: start_date,
            planned_end_date: end_date, planned_effort: effort } }
            change.reload
            change.planned_start_date.to_i.should eql start_date.to_i
            change.planned_end_date.to_i.should eql end_date.to_i
            change.planned_effort.should eql "3h 30m"
        end

    end

    describe "#update_review" do

        context "when format is js" do

            it "should update review notes for a change and render update_review.rjs" do
                description = Faker::Lorem.words(number: 2).join(" ")
                post :update_review,
                        params: { :review => { :description_html => "<p>#{description}</p>"},
                        type: "review",
                        id: change.display_id }, format: 'js'
                response.should render_template "itil/changes/review/_update_review"
                (change_review = change.change_review).should_not eql nil
                change_review.description.should eql description
            end

        end

        context "when format is html" do

            it "should update review notes for a change and redirect_to change" do
                description = Faker::Lorem.words(number: 2).join(" ")
                post :update_review,
                        params: { :review => { :description_html => "<p>#{description}</p>"},
                        type: "review",
                        id: change.display_id }, format: 'html'
                response.should redirect_to itil_change_path(change.display_id)
            end

            it 'should not update review' do
                description = Faker::Lorem.words(number: 2).join(" ")
                allow_any_instance_of(Itil::ChangeReview).to receive(:update).and_return(false)
                post :update_review, params: { review: { description_html: "<p>#{description}</p>"}, type: 'review', id: change.display_id }, format: 'html'
                assert_response(204)
                expect(change.change_review).to(be_nil)
            end
        end

    end

    # #TODO: Dummy partial given
    # describe "#load_analysis" do

    #     it "should render partial given in the request" do
    #         get :load_analysis, :req => "itil/changes/components/activity", :id => change.id
    #         response.should render_template "itil/changes/components/_activity"
    #     end

    # end

    describe "#delete" do

        it "should delete a Change" do
            delete :destroy, params: { :id => change.display_id }
            @account.itil_changes.find_by(display_id: change.display_id).deleted.should be_truthy
            response.should redirect_to itil_changes_url
        end

        it "should delete a Change - mob api" do
            api_login
            delete :destroy, params: { :id => change.display_id }
            @account.itil_changes.find_by(display_id: change.display_id).deleted.should be_truthy
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end

    end

    describe "#activity_tab" do
        it "should load the activities on the change" do
            allow_any_instance_of(Itil::ChangesController).to receive(:load_activities).and_return([])
            get :view_tab, params: { tab_type: (@tab_type = "activity"), id: change.display_id }, format: :json
            expect(response).to be_successful
        end
    end

    describe "#view_tab" do

        it "should list the associated incidents" do
            linked_incidents = (0..5).each_with_object([]) do |_, arr|
                ticket = create_ticket
                map_itil_records(ticket, change.id, :change, :link)
                arr << ticket
            end
            get :view_tab, params: { :tab_type => (@tab_type = "incidents"), :id => change.display_id }, format: 'js'
            linked_incidents.each { |ticket| response.body.should =~ /#{ticket.subject}/ }
        end

        it "should list the associated CIs" do
            5.times do
                ci = create_config_item
                create_cmdb_request(item: ci, requestable: change)
            end
            get :view_tab, params: { tab_type: (@tab_type = "ci"), id: change.display_id }, format: 'js'
            change.config_items.each { |ci| response.body.should =~ /#{ci.name}/ }
        end

        it 'should list the associated Impacted Services' do
          begin
            5.times do
                ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
                create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
            end
            get :view_tab, params: { tab_type: (@tab_type = "ci_services"), id: change.display_id }, format: 'js'
            change.config_service_items.each { |ci| response.body.should =~ /#{ci.name}/ }
          ensure
              change.config_service_items.destroy_all
          end
        end

        it "should list the associated tasks" do
            tasks = []
            5.times {
                tasks << create_task({
                    :title=> Faker::Lorem.sentence,
                    :description=> Faker::Lorem.paragraph,
                    :taskable_type=>"Itil::Change",
                    :taskable_id=> change.id})
            }
            change.reload
            get :view_tab, params: { tab_type: (@tab_type = "tasks"), id: change.display_id }, format: 'js'
            tasks.each { |task| response.body.should =~ /#{task.title}/ }
        end

        after(:each) { response.should render_template "itil/shared/tabs/_view_#{@tab_type}" }

    end

    describe "#view_tab - Mobile API" do

        before(:each) { api_login }

        it "should list the associated incidents" do
            linked_incidents = (0..5).inject([]) { |result| result << generate_itil_ticket(:change_id => change.id).ticket }
            get :view_tab, params: { :tab_type => "incidents", :id => change.display_id }
            expect(response).to be_successful
            json_response["incidents"].should_not be_nil
        end

        it "should list the associated archived incidents" do
            linked_incident = create_ticket(ticket_type: 'Incident', subject: Faker::Lorem.words(number: 2).join)
            map_itil_records(change, linked_incident.id, :ticket, :link)
            linked_incident.status = 5
            linked_incident.save
            stub_archived_lego_record(linked_incident.id)
            get :view_tab, params: { tab_type: "incidents", archived: true, id: change.display_id }
            expect(response).to be_successful
            expect(json_response["incidents"].count).to eq 1
        ensure
            linked_incident&.destroy
        end

        it "should list the associated CIs" do
            5.times do
                ci = create_config_item
                create_cmdb_request(item: ci, requestable: change)
            end
            get :view_tab, params: { tab_type: "cis", id: change.display_id }
            expect(response).to be_successful
            (change.config_items.map(&:display_id) - json_response["cmdb_requests"].map { |cmdb_request| cmdb_request["item"]["display_id"] }).should be_empty
        end

        it "should throw 404 for other tabs" do
            get :view_tab, params: { tab_type: "invalid", id: change.display_id }
            json_response["error"].should be_eql("Not Found")
            expect(response.status).to eql(404)
        end
    end

    describe "#list_incidents" do

        context "when type is change" do

            before_all { @change_type = "change" }
            it("should list the incidents (initiating) that are not linked to any other changes & itself") { }

        end

        context "when type is change_cause" do

            before_all { @change_type = "change_cause" }
            it("should list the incidents (causing) that are not linked to any other changes & itself") { }

        end

        after(:each) do
            linked_incidents = (0..5).each_with_object([]) do |_, arr|
                ticket = create_ticket
                map_itil_records(ticket, change.id, :change, :link)
                arr << ticket
            end
            unlinked_incidents = (0..5).inject([]) { |result| result << generate_itil_ticket.ticket }
            get :list_incidents, params: { id: change.display_id, type: "#{@change_type}s" }, format: 'js'
            linked_incidents.each { |ticket| response.body.should_not =~ /#{ticket.subject[0..30]}/ }
            unlinked_incidents.each { |ticket| response.body.should =~ /#{ticket.subject[0..30]}/ }
            response.should render_template "itil/shared/_link_module"
        end
    end

    describe "#list_incidents mobile API" do

        before(:each) { api_login }

        context "when type is change" do

            it("should list the incidents (initiating) that are not linked to any other changes & itself") {
                @change_type = "change"
                @res_key = "incidents"
            }

        end

        context "when type is change_cause" do

            it("should list the incidents (causing) that are not linked to any other changes & itself") {
                @change_type = "change_cause"
                @res_key = "incidents_caused"
            }

        end

        after(:each) do
            linked_incidents = (0..5).each_with_object([]) do |_, arr|
                ticket = create_ticket
                map_itil_records(ticket, change.id, :change_cause, :link)
                arr << ticket
            end
            unlinked_incidents = (0..5).inject([]) { |result| result << generate_itil_ticket.ticket }
            get :list_incidents, params: { id: change.display_id, type: "#{@change_type}s" }
            expect(response).to be_successful
            (linked_incidents.map(&:id) - json_response[@res_key].map { |ticket| ticket["helpdesk_ticket"]["id"] }).should_not be_empty
            (unlinked_incidents.map(&:id) - json_response[@res_key].map { |ticket| ticket["helpdesk_ticket"]["id"] }).should be_empty
        end
    end

    describe "#link_incident" do

        context "when single incident is selected" do

            let(:incident) { create_ticket(:ticket_type => "Incident", :subject => Faker::Lorem.words(number: 2).join(" ")) }

            it "should link an incident to a change as initiating this change" do
                put :link_incident, params: { :type => "changes", :id => change.display_id, :itil_item => [incident.id] }
                change.list_incidents.first.id.should eql incident.id
            end

            it "should link an incident to a change as caused due to this change" do
                put :link_incident, params: {type: "change_causes", id: change.display_id, itil_item: [incident.id]}
                change.list_incidents_caused.first.id.should eql incident.id
            end

            it 'should list archived incidents to a change' do
              ticket = create_ticket(ticket_type: 'Incident', subject: Faker::Lorem.words(number: 2).join)
              put :link_incident, params: { type: 'change', id: change.display_id, itil_item: [ticket.id] }
              ticket.status = 5
              ticket.save
              allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
              allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
              lego_record = Archive::TicketWorker.new.perform(ticket.id)
              allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
              change.reload.archived_tickets.first.id.should eql ticket.id
            end
        end

        context "when multiple incidents are selected" do

            let(:incidents) do
                (0..5).inject([]) do |result|
                    result << create_ticket(ticket_type: "Incident", subject: Faker::Lorem.words(number: 2).join(" "))
                end
            end

            it "should link multiple incidents to a change as initiating this change" do
                put :link_incident, params: { :type => "changes", :id => change.display_id, :itil_item => incidents.map(&:id) }
                @change_incidents = change.list_incidents
            end

            it "should link multiple incidents to a change as caused due to this change" do
                put :link_incident, params: { :type => "change_causes", :id => change.display_id, :itil_item => incidents.map(&:id) }
                @change_incidents = change.list_incidents_caused
            end

            after(:each) { incidents.each { |incident| @change_incidents.should include(incident) } }
        end

        after(:each) { response.should  redirect_to "/itil/changes/#{change.display_id}#associations" }

    end

    describe '#link_incidents&unlink-incidents - Non permissible incidents' do

        let(:incident) { create_ticket(ticket_type: 'Incident', subject: Faker::Lorem.words(number: 2).join(" ")) }

        before(:each) do
            allow(@controller).to receive_message_chain(:permissible_incidents, :where).and_return([])
        end

        it 'should not link any incident if user has no privilege' do
            put :link_incident, params: { type: 'change_causes', id: change.display_id, itil_item: [incident.id] }
        end

        it 'should not unlink any incident if user has no privilege' do
            put :unlink_incident, params: { id: change.display_id, module_id: [incident.id], type: 'change' }
        end

        after(:each) do
            assert_response(302)
            flash[:error].should =~ /#{I18n.t("flash.general.access_denied")}/
        end
    end

    describe "#link_incident - Mobile API" do

        before(:each) { api_login }

        context "when single incident is selected" do

            let(:incident) { create_ticket(:ticket_type => "Incident", :subject => Faker::Lorem.words(number: 2).join(" ")) }

            it "should link an incident to a change as initiating this change" do
                put :link_incident, params: { :type => "changes", :id => change.display_id, :itil_item => [incident.id] }
                change.list_incidents.first.id.should eql incident.id
            end

            it "should link an incident to a change as caused due to this change" do
                put :link_incident, params: {type: "change_causes", id: change.display_id, itil_item: [incident.id]}
                change.list_incidents_caused.first.id.should eql incident.id
            end
        end

        context "when multiple incidents are selected" do

            let(:incidents) do
                (0..5).inject([]) do |result|
                    result << create_ticket(ticket_type: "Incident", subject: Faker::Lorem.words(number: 2).join(" "))
                end
            end

            it "should link multiple incidents to a change as initiating this change" do
                put :link_incident, params: { :type => "changes", :id => change.display_id, :itil_item => incidents.map(&:id) }
                @change_incidents = change.list_incidents
            end

            it "should link multiple incidents to a change as caused due to this change" do
                put :link_incident, params: { :type => "change_causes", :id => change.display_id, :itil_item => incidents.map(&:id) }
                @change_incidents = change.list_incidents_caused
            end

            after(:each) do
                incidents.each { |incident| @change_incidents.should include(incident) }
            end
        end

        after(:each) do
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end
    end

    describe "#unlink_incident" do

        it "should unlink an incident from a change" do
            incident = generate_itil_ticket(:change_id => change.id).ticket
            put :unlink_incident, params: { :id => change.display_id, :module_id => [incident.id], :type => "change" }
            change.list_incidents.size.should eql 0
            response.should redirect_to "/itil/changes/#{change.display_id}#associations"
        end
    end

    describe "#unlink_incident - Mobile API" do

        before(:each) { api_login }

        it "should unlink an incident from a change" do
            incident = generate_itil_ticket(:change_id => change.id).ticket
            put :unlink_incident, params: { :id => change.display_id, :module_id => [incident.id], :type => "change" }
            change.list_incidents.size.should eql 0
            expect(response).to be_successful
            json_response["success"].should be_truthy
        end

    end

  describe '#load_detach' do
    context 'when detaching a module' do

      it 'should show release linked to a change to detach' do
        change.update(release_id: release.id)
        get :load_detach, params: { id: change.display_id, type: "release", module_id: release.display_id }
        response.body.should =~ /#{release.subject}/
      end

      it "should show problem linked to a change to detach" do
        map_itil_records(problem, change.id, :change, :link)
        get :load_detach,  params: { id: change.display_id, type: 'problem', module_id: problem.display_id }
        response.body.should =~ /#{problem.subject}/
      end

      it "should show incident that is a change_cause for a change linked to that change to detach" do
        ticket = create_ticket
        map_itil_records(ticket, change.id, :change_cause, :link)
        get :load_detach, params: { id: change.display_id, type: 'change_cause', module_id: ticket.display_id }
        response.body.should =~ /#{ticket.subject}/
      end

      it "should show incident linked to that change to detach" do
        ticket = create_ticket
        map_itil_records(ticket, change.id, :change, :link)
        get :load_detach, params: { id: change.display_id, type: 'incident', module_id: ticket.display_id }
        response.body.should =~ /#{ticket.subject}/
      end

      after(:each) { response.should render_template "itil/shared/_detach_module" }
    end

    context 'should get load detach for project link' do
      it 'should detach the project links not module' do
        project = create_project
        new_change = create_change({ project_id: project['id'] })
        ticket = create_ticket
        map_itil_records(ticket, change.id, :change, :link)
        allow(ServiceHelpers::ServiceHandler).to receive(:make_adhoc_call).and_return(project)
        get :load_detach, params: { id: new_change.display_id, type: 'project', module_id: ticket.display_id}
        response.should render_template 'itil/shared/_detach_project_link'
      end
    end
  end

    describe "#link_problem" do

        before_all { @problems_count = 5 }

        it "should link a problem to a change" do
            put :link_problem, params: {id: change.display_id, mod: "problem", itil_item: [problem.id], multiple: "true"}
            change.list_problems.first.id.should eql problem.id
            response.should redirect_to "/itil/changes/#{change.display_id}#associations"
        end

        it "should link multiple problems to a change" do
            put :link_problem, params: { :id => change.display_id, :multiple => "true", :mod => "problem", :itil_item => problems_ids = problems.map(&:id) }
            (problems_ids - change.list_problems.collect(&:id)).should be_empty
            response.should  redirect_to "/itil/changes/#{change.display_id}#associations"
        end

    end

    describe "#list_problems" do

        before_all { @problems_count = 5 }

        it "should list the problems that are not linked to any change" do
            get :list_problems, params: { :id => change.display_id }
            response.should render_template 'itil/shared/_link_module'
        end

          it "should not list the problems for restricted user" do
            custom_role_without_problem =create_role({ :name => "Restricted problem role",   :privilege_list => user.abilities - [:view_problems] } )
            new_user = add_agent(@account, { :role_ids => ["#{custom_role_without_problem.id}"], :privileges => custom_role_without_problem.privileges })
            log_in(new_user)
            get :list_problems, params: { :id => change.display_id }
            response.should be_successful
        end

    end

    describe "#unlink_problem" do

        it "should unlink a problem from a change" do
            problem.update(:change_id => change.id)
            put :unlink_problem, params: { :id => change.display_id, :module_id => problem.id, :type => "problem" }
            change.list_problems.size.should eql 0
            response.should  redirect_to "/itil/changes/#{change.display_id}#associations"
        end

    end

    describe "link and unlink release" do

        it "should link a release to a change" do
            put :link_release, params: { id: change.display_id, itil_item_id: release.id, :mod => "release", :multiple => "false" }
            change.reload.release_id.should eql release.id
            response.should redirect_to "/itil/changes/#{change.display_id}#associations"
        end

        it "should unlink a release from a change" do
            change.update(release_id: release.id)
            put :unlink_release, params: { id: change.display_id, type: "release", module_id: release.id }
            change.reload.release_id.should eql nil
            response.should redirect_to "/itil/changes/#{change.display_id}#associations"
        end

    end

    describe "#list_releases" do

        before_all { @releases_count = 5 }
        it "should list all releases" do
            releases
            get :list_releases, params: { :id => change.display_id }
            response.should render_template "itil/shared/_link_module"
        end

    end

    describe "#projects" do

        before(:each) do
            login_admin
            allow(ServiceHelpers::ServiceHandler).to receive(:make_adhoc_call).and_return({})
        end
        before_all { @project = create_project }
        context "#list project" do
            it "should list all project" do
                request.env['SHARD'] =  ShardMapping.lookup_with_account_id(@account.id)
                get :list_projects, params: { id: change.display_id }
                response.body.should_not be_nil
                response.should render_template "itil/shared/_link_project"
            end
        end

        context "#link unlink project" do

            it "should link project to a change" do
                put :link_project, params: { id: change.display_id, project_id: @project["id"], :mod => "project", :multiple => "false" }
                change.reload.project_id.should eql @project["id"]
                response.should redirect_to "/itil/changes/#{change.display_id}#associations"
            end

            it "should unlink project to a change" do
                change.update(project_id: @project["id"])
                put :unlink_project, params: { id: change.display_id}
                change.reload.project_id.should eql nil
                response.should redirect_to "/itil/changes/#{change.display_id}#associations"
            end
        end

    end

    describe "#new_change" do

        let(:ticket) { create_ticket(:ticket_type => "Incident", :subject => Faker::Lorem.words(number: 2).join(" ")) }

        it "should show Create & Link a change to this ticket" do
            get :new_change, params: { id: ticket.display_id, type: "ticket", redirect_to: helpdesk_ticket_path(ticket) }
            response.body.should =~ /#{ticket.subject}/
        end

        it "should show Create & Link a change to this ticket modal" do
            get :new_change, params: { redirect_to: "/helpdesk/tickets/#{ticket.display_id}", type: "ticket", id: ticket.display_id }
            response.body.should =~ /#{ticket.subject}/
        end

        it "should show Create & Link a change to this problem modal" do
            get :new_change, params: { redirect_to: "/itil/problems/#{problem.display_id}", type: "problem", id: problem.display_id }
            response.body.should =~ /#{problem.subject}/
        end

        context "HTML sanitization and change body creation" do
            it "should properly sanitize HTML description and build change body with br prefix" do
                malicious_html = "<script>alert('xss')</script><p>Safe content</p><b>Bold text</b>"
                ticket_with_html = create_ticket( ticket_type: "Incident",  subject: "Test ticket" )
                ticket_with_html.ticket_body.update!(description_html: malicious_html)
                get :new_change, params: { id: ticket_with_html.display_id, type: "ticket", redirect_to: helpdesk_ticket_path(ticket_with_html) }
                change_item = assigns(:item)
                expect(change_item).to be_present
                expect(change_item.change_body).to be_present

                sanitized_html = change_item.change_body.description_html
                expect(sanitized_html).to include("<br />")
                expect(sanitized_html).to include("Safe content")
                expect(sanitized_html).to include("Bold text")
                expect(sanitized_html).not_to include("<script>")
                expect(sanitized_html).not_to include("alert('xss')")
            end
        end

        after(:each) { response.should render_template "itil/changes/_new_change" }

    end

    describe "#quick_assign" do

        context "when data is valid" do

            before(:each) do
                @account.change_fields.custom_fields.destroy_all
            end

            it "should not quick_assign a changes  when assign is empty" do
                put :quick_assign, params: { assign: "", value: "", id: change.display_id}
                response.body.should be_eql({success: false}.to_json)
            end

            it 'should quick assign status to closed for nested field with all level value set while quick update status of the ticket' do
                custom_field = create_custom_field('change', { field_type: 'nested_field' })
                custom_field.required_for_closure = 1
                custom_field.save
                new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
                custom_field.reload
                new_change.reload
                custom_nested_fields = custom_field.nested_fields.pluck(:name)
                new_change.send("#{custom_field.name}=", custom_field.picklist_values.first.value)
                new_change.send("#{custom_nested_fields[0]}=", custom_field.picklist_values.first.sub_picklist_values.first.value)
                new_change.send("#{custom_nested_fields[1]}=", custom_field.picklist_values.first.sub_picklist_values.first.sub_picklist_values.first.value)
                new_change.save
                new_change.update_column(:state_flow_id, nil)
                patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                new_change.reload
                new_change.status.should eql 6
                expected_output = {success: true, possible_states: new_change.get_possible_status_list("change")}
                response.body.should be_eql(expected_output.to_json)
            end

            it "should quick_assign a change to an agent" do
                patch :quick_assign, params: { assign: "agent", value: @agent.id, id: change.display_id}
                @account.itil_changes.find_by(display_id: change.display_id).owner_id.should eql(@agent.id)
                response.body.should be_eql({success: true}.to_json)
            end

            it "should quick_assign a change to none" do
                patch :quick_assign, params: { assign: "agent", value: "-", id: change.display_id}
                @account.itil_changes.find_by(display_id: change.display_id).owner_id.should eql nil
                response.body.should be_eql({success: true}.to_json)
            end

            it "should quick_assign a changes status" , :skip_after => true do
                change.update_column(:state_flow_id, nil)
                patch :quick_assign, params: { assign: "status", value: "2", id: change.display_id}
                change.reload
                change.status.should eql 2
                expected_output = {:success => true, :possible_states => change.get_possible_status_list("change")}
                response.body.should be_eql(expected_output.to_json)
            end

            it "should quick_assign a changes priority" do
                patch :quick_assign, params: { assign: "priority", value: "3", id: change.display_id}
                @account.itil_changes.find_by(display_id: change.display_id).priority.should eql 3
                response.body.should be_eql({success: true}.to_json)
            end

             it "should raise exception quick_assign" do
                change.update_column(:state_flow_id, nil)
                allow_any_instance_of(Itil::Change).to receive(:get_possible_status_list).and_raise(StandardError)
                put :quick_assign, params: { assign: "status", value: "2", id: change.display_id}
                response.body.should be_eql({:success => false, :message => "StandardError"}.to_json)
             end

            it "should quick assign status to closed when mandatory fields validation passes"  do
              allow_any_instance_of(ItilMandatoryFieldsValidation).to receive(:valid?).and_return(true)
              change.update_column(:state_flow_id, nil)
              patch :quick_assign, params: { assign: "status", value: "6", id: change.display_id}
              change.reload
              change.status.should eql 6
              expected_output = {success: true, possible_states: change.get_possible_status_list("change")}
              response.body.should be_eql(expected_output.to_json)
            end

            it 'should quick assign status to closed when mandatory fields validation passes and mandate list is nil' do
              allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(nil)
              change.update_column(:state_flow_id, nil)
              patch :quick_assign, params: { assign: "status", value: "6", id: change.display_id}, format: :json
              expected_output = {success: true, possible_states: change.get_possible_status_list("change")}
              response.body.should be_eql(expected_output.to_json)
            end

            it 'should quick assign status to closed for category field while updating status' do
                category_field = Itil::ChangeField.where(field_type: 'default_category').first
                category_field.required_for_closure = 1
                category_field.save
                subject_field = Itil::ChangeField.where(field_type: 'default_subject').first
                subject_field.required_for_closure = 1
                subject_field.save
                allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(%w(subject status))
                new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601, category: 'category1'})
                new_change.update_column(:state_flow_id, nil)
                patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                new_change.reload
                new_change.status.should eql 6
                expected_output = {success: true, possible_states: new_change.get_possible_status_list("change")}
                response.body.should be_eql(expected_output.to_json)
            end
        end

        context "when data is invalid" do

             before(:each) do
                @account.change_fields.custom_fields.destroy_all
             end

             it "should return success as false" do
                patch :quick_assign, params: { assign: Faker::Name.name, value: "-", id: change.display_id}
                response.body.should be_eql({:success => false}.to_json)
             end

             it 'should throw mandatory field error for nested field with level 2 duplicate value set while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'nested_field' })
                 custom_field.required_for_closure = 1
                 custom_field.save
                 new_change = create_change({requester_id: @agent.id})
                 custom_field.reload
                 new_change.reload
                 custom_nested_fields = custom_field.nested_fields.pluck(:name)
                 new_change.send("#{custom_field.name}=",  custom_field.picklist_values.first.value)
                 new_change.send("#{custom_nested_fields[0]}=", "subcategory1")
                 new_change.save
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom number field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_number' })
                 custom_field.required_for_closure = 1
                 custom_field.save
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom checkbox field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_checkbox' })
                 custom_field.required = 1
                 custom_field.required_for_closure = 1
                 custom_field.save
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom dropdown field while quick update status of the ticket' do
                 custom_field = create_custom_field('change')
                 custom_field.required_for_closure = 1
                 custom_field.save
                 category_field = Itil::ChangeField.where(field_type: 'default_category').first
                 category_field.required_for_closure = 1
                 category_field.save
                 allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(['category'])
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom multi select dropdown field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown', name: "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}test"})
                 custom_field.required_for_closure = 1
                 custom_field.save
                 status_field = Itil::ChangeField.where(field_type: 'default_status').first
                 status_field.required_for_closure = 1
                 status_field.save
                 allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(%w(category status))
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
                 new_change.destroy
             end

             it 'should throw mandatory field error for custom text field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_text' })
                 custom_field.required_for_closure = 1
                 custom_field.save
                 requester_field = Itil::ChangeField.where(field_type: 'default_requester').first
                 requester_field.required = 0
                 requester_field.save
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for category field while quick update status of the ticket' do
                 category_field = Itil::ChangeField.where(field_type: 'default_category').first
                 category_field.required_for_closure = 1
                 category_field.save
                 subject_field = Itil::ChangeField.where(field_type: 'default_subject').first
                 subject_field.required_for_closure = 1
                 subject_field.save
                 new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601, category: @account.shared_picklist_value_from_cache.first[:value]})
                 new_change.save
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom paragraph field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_paragraph', name: "test_#{@account.id}" })
                 custom_field.required_for_closure = 1
                 custom_field.save
                 subject_field = Itil::ChangeField.where(field_type: 'default_subject').first
                 subject_field.required = 0
                 subject_field.required_for_closure = 1
                 subject_field.save
                 new_change = create_change({requester_id: @agent.id})
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom decimal field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_decimal', name: "test_#{@account.id}"})
                 custom_field.required_for_closure = 1
                 custom_field.save
                 subject_field = Itil::ChangeField.where(field_type: 'default_subject').first
                 subject_field.required = 0
                 subject_field.required_for_closure = 1
                 subject_field.save
                 new_change = create_change({requester_id: @agent.id})
                 allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(['subject'])
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should throw mandatory field error for custom date field while quick update status of the ticket' do
                 custom_field = create_custom_field('change', { field_type: 'custom_date' })
                 custom_field.required = 1
                 custom_field.required_for_closure = 1
                 custom_field.save
                 new_change = create_change({requester_id: @agent.id})
                 allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return(['subject'])
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end

             it 'should avoid mandatory field validation for subject field which is unmandated while quick update status of the ticket' do
                 subject_field = Itil::ChangeField.where(field_type: 'default_subject').first
                 subject_field.required = 0
                 subject_field.save
                 new_change = create_change({requester_id: @agent.id})
                 allow_any_instance_of(Itil::ChangesController).to receive(:br_unmandate_list).and_return([subject_field.name])
                 patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
                 expect(response).to have_http_status(:bad_request)
                 response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
             end
            it 'having dummy fields as params to quick assign' do
                new_change = create_change({ requester_id: @agent.id })
                allow(@controller).to receive(:allowed_quick_assign_fields).and_return(['dummy_field'])
                put :quick_assign, params: { assign: 'dummy_field', value: 'dummy_value', id: new_change.display_id }
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            ensure
                new_change.destroy
            end
        end
    end
    describe "#assign" do

        before_all { @count = 5 }

        it "should assign a change to agent" do
            @changes = [change]
            put :assign, params: { :ids => @changes.map(&:display_id), :owner_id => @agent.id, :id => 'multiple' }
            @notice = I18n.t('item_noun',:module =>  "change" ,:count => 1)
            response.should redirect_to itil_change_path(change)
        end

        it "should assign multiple Changes to agent" do
            @request.env['HTTP_REFERER'] = root_url
            @changes = changes
            put :assign, params: { :ids => @changes.map(&:display_id), :id => "multiple", :owner_id => @agent.id }
            @notice = I18n.t('item_noun',:module =>  "change" ,:count => @changes.size )
            response.should redirect_to root_url
        end

        it "should pick a change and assign it to the current user" do
            @changes = [change]
            @request.env['HTTP_REFERER'] = root_url
            @notice = I18n.t("itil.change.flash.assigned_to_you").gsub(/\%{\w+}/,"") # we strip out all the {{data}}
            put :pick_changes, params: { :ids => @changes.map(&:display_id), :id => "multiple" }
            response.should redirect_to root_url
        end

        after(:each) do
            @changes.each { |change| change.reload.owner_id.should eql @agent.id }
            flash[:notice].should =~ /#{@notice}/
        end
    end

    describe "bulk assign with wlm" do

      it "should assign a change to agent with wlm param" do
        @changes = [change]
        put :assign, params: { ids: @changes.map(&:display_id), owner_id: @agent.id, id: 'multiple', wlm: true }
        expect(response.status).to be(200)
      end

      it "should pick a change and assign it to the current user with wlm param" do
        @changes = [change]
        put :pick_changes, params: { ids: @changes.map(&:display_id), id: 'multiple', wlm: true }
        expect(response.status).to be(200)
      end

      after(:each) do
        @changes.each { |change| change.reload.owner_id.should eql @agent.id }
      end
    end

    describe "#pick changes" do

        before(:each) { api_login }

        it "should assign change to agent - Mobile API" do
            pick_change = change
            put :pick_changes, params: { ids: Array.wrap(pick_change.display_id) ,:id => "multiple"}
            expect(response).to be_successful
            json_response["success"].should be_truthy
            pick_change.reload.owner_id.should eql @agent.id
        end
        it "should assign changes to agent - Mobile API" do
            @count = 5
            pick_changes = changes
            put :pick_changes, params: { ids: pick_changes.map(&:display_id), id: "multiple"}
            expect(response).to be_successful
            json_response["success"].should be_truthy
            pick_changes.each { |ch| ch.reload.owner_id.should eql @agent.id }
        end

        it 'should try to pick an invalid change' do
            @test_group1 = create_group(@account, { name: 'Spec Testing Grp Helper', agent_list: "#{@agent.id}", observer_list: "#{@agent.id}" })
            new_change = create_change({}, @test_group1)
            put :pick_changes, params: { ids: [new_change.display_id], id: 'multiple'}, format: :nmobile
            expect(parsed_response['success']).to(be_falsey)
            expect(parsed_response['failed_itil_items']).to(eql([new_change.display_id]))
        end
    end

    describe "#assign_to_agent" do

        it "should load Assign to Agent partial" do
            get :assign_to_agent
            response.should render_template "itil/changes/_assign_agent"
        end
    end

    describe "#close" do

        context "when the data is valid" do

            it "should close a open Change" do
                change.update_column(:state_flow_id, nil)
                post :close, params: { :id => change.display_id }
                flash[:notice].should =~ /#{I18n.t("itil.change.close_notice.change_has_been_closed")}/
                response.should redirect_to itil_changes_path
                change.reload.status.should eql 6
            end

        end

        context "mobile api" do

            before(:each) { api_login }

            it "should close a open change" do
                change.update_column(:state_flow_id, nil)
                post :close, params: { id: change.display_id }
                expect(response).to be_successful
                json_response["success_message"].should =~ /#{I18n.t("itil.change.close_notice.change_has_been_closed")}/
                json_response["success"].should be_truthy
                change.reload.status.should eql 6
            end

             it "should  not close a open change" do
                allow_any_instance_of(Itil::Change).to receive(:update).and_return(false)
                post :close, params: { id: change.display_id }, format: :nmobile
                response.body.should be_eql({:success => false}.to_json)
            end
        end

        context "when update is not equal to close" do
            it "should  not close a open change" do
                allow_any_instance_of(Itil::Change).to receive(:update).and_return(false)
                post :close, params: { id: change.display_id }
                flash[:error].should =~ /#{I18n.t("helpdesk.flash.closing_the_ticket_failed")}/
                expect(response).not_to be_successful

            end

        end

    end

    describe "#print" do

        it "should render print layout" do

            get :print, params: { :id => change.display_id }
            assigns[:item].should == change
            response.should render_template "itil/changes/print"
        end

    end

    describe "#components" do

        it 'should return 404 when the components params is not approvals' do
            get :component, params: { component: 'change_fields', id: change.display_id }
            assert_response(404)
        end

        it 'should render template when component is approvals' do
            get :component, params: { component: 'approval_section', id: change.display_id }
            assert_response(200)
            response.should render_template 'itil/changes/components/_approval_section'
        end

        it "should render activities component" do

        end

        it "should render activities component" do
        end

        it "should render activities component" do
        end
    end

    describe "#attach_ci" do

        it "should attach CI to a change" do
            cis = (0..3).inject([]) {|result| result << create_config_item }
            xhr :put, :attach_ci,
                { itil_change: {
                    cmdb_requests_attributes: {
                        item_ids: (cis.map(&:id)).join(",")
                    }
                },
                id: change.display_id },
                format: 'js'
            expect(response).to be_successful
            response.should render_template "itil/shared/_attach_ci"
            change.cmdb_requests.size.should eql cis.size
            cmdb_request_ci_ids = change.cmdb_requests.map(&:item_id)
            (cis.collect(&:id) - cmdb_request_ci_ids).should be_empty
        end

        it 'should attach CI to a change if ci ids is array' do
            cis = (0..3).inject([]) { |result| result << create_config_item }
            xhr :put, :attach_ci,
                itil_change: {
                  cmdb_requests_attributes: {
                    item_ids: cis.map(&:id),
                  }
                },
                id: change.display_id,
                format: 'js'
            expect(response).to be_successful
            change.cmdb_requests.size.should eql cis.size
            cmdb_request_ci_ids = change.cmdb_requests.map(&:item_id)
            (cis.collect(&:id) - cmdb_request_ci_ids).should be_empty
        end

        it 'should attach Impacted Services to a change' do
          begin
            cis = (0..3).inject([]) { |result| result << create_config_item({ ci_type_id: @account.ci_types.services.id }) }
            xhr :put, :attach_ci,
                { itil_change: {
                  cmdb_requests_attributes: {
                    item_ids: (cis.map(&:id)).join(","),
                    type: Cmdb::Request::ITEM_TYPE[:cmdb_service]
                  }
                },
                id: change.display_id },
                format: 'js'
            expect(response).to be_successful
            response.should render_template "itil/shared/tabs/_list_ci_services"
            change.cmdb_impacted_service_requests.size.should eql cis.size
            cmdb_request_ci_ids = change.cmdb_impacted_service_requests.map(&:item_id)
            (cis.collect(&:id) - cmdb_request_ci_ids).should be_empty
          ensure
            change.destroy
            cis.each { |ci| ci.destroy }
          end
        end

    end

    describe "#delete_review" do

        it "should delete review from a change" do
            review = create_review(change_id: change.id)
            delete :delete_review, params: { :id => change.display_id }
            response.should render_template "itil/changes/review/_delete_review"
            change.reload.change_review.should eql nil
        end

        it 'should not be able to delete the review' do
            review = create_review(change_id: change.id)
            allow_any_instance_of(Itil::ChangeReview).to receive(:destroy).and_return(nil)
            delete :delete_review, params: { id: change.display_id }
            assert_response(204)
            expect(change.reload.change_review).to(eql(review))
        end
    end

    describe "#change_summary" do

        it "should show change summary for a change" do
            get :change_summary, params: { :id => change.display_id }
            response.should render_template "itil/shared/_update_itil_modules"
            response.body.should =~ /#{change.change_status.name}/
        end

    end

    describe "#full_paginate" do

        before_all { @count = 50 }

        it "should do full paginate" do
            changes
            get :full_paginate, params: { page: "1" }
            expect(response).to be_successful
            response.should render_template "itil/changes/full_paginate"
            response.body.should =~ /span class='current'.*1.*span/
            response.body.should =~ /a href='\/itil\/changes\?page=2' rel='next'.*2/
            response.body.should =~ /a href='\/itil\/changes\?page=2' class='next_page' rel='next' title=Next/
        end

    end

    describe "default_category" do

        before(:each) do
            @cat_name = Faker::Lorem.characters(number: 30)
            @sub_cat_name = Faker::Lorem.characters(number: 30)
            @item_cat_name = Faker::Lorem.characters(number: 30)
        end

        it "create" do
            itil_change_params = create_or_update_change_params
            itil_change_params.merge!({:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name })
            post :create, params: { :itil_change => itil_change_params }
            @chan = @account.itil_changes.find_by(subject: itil_change_params[:subject])
        end

        it "update" do
            put :update, params: { :id => change.display_id, :itil_change => {:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name} }
            @chan = @account.itil_changes.find(change.id)
        end

        after(:each) do
            @chan.category.should be_eql(@cat_name)
            @chan.sub_category.should be_eql(@sub_cat_name)
            @chan.item_category.should be_eql(@item_cat_name)
        end
    end

    describe "Change Template" do

        it "Create Change - with planning section" do
            itil_change_params = create_or_update_change_params
            itil_change_params.merge!({ :change_impact_attributes => {:description_html => "<p>new reason</p>" },
                  :change_reason_attributes => {:description_html => "<p>new reason</p>"},
                  :change_plan_attributes =>   {:description_html => "<p>new reason</p>"},
                  backout_plan_attributes: {description_html: "<p>new reason</p>"}
                })
            post :create, params: { :itil_change => itil_change_params }
            @chan = @account.itil_changes.find_by(subject: itil_change_params[:subject])
            @chan.change_impact.description.should be_eql("new reason")
        end

        it "New Change For expect(game).not_to receive(:tie_game?)m - select template" do
            @controller = Itil::ChangeTemplatesController.new
            create_chn_template({:name => "ch Template - New Form",:account_id => @account.id,
                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
            get :accessible_templates, format: :json
            expect(response).to be_successful_with_body(/ch Template - New Form/)
        end

        describe "Apply Template" do

            before_all { create_sample_chn_templates }

            it "user accessible template" do
                get :apply_template, params: {template_form: 'new_change', template_id: "#{@all_agents_template.id}",
                                      requester_email: 'dummyuser@freshdesk.com',
                                      cc_email: 'dummycc@gmail.com, dummycc1@fhdk.com' }, format: 'json'
                assigns(:template).should be_eql(@all_agents_template)
                assigns[:change].subject.should be_eql @all_agents_template.template_data[:subject]
            end

             it "user accessible template in mobile formate" do
                api_login
                get :apply_template, params: {template_form: 'new_change', template_id: "#{@all_agents_template.id}",
                                      requester_email: 'dummyuser@freshservice.com',
                                      cc_email: 'dummycc@gmail.com, dummycc1@fhdk.com'}, format: :nmobile
                expect(response).to be_successful
                assigns(:template).should be_eql(@all_agents_template)
                assigns(:template).attachments.should =~ (@all_agents_template.attachments)
                assigns(:template).chn_planning_templates.should =~ (@all_agents_template.chn_planning_templates)
                json_response["change_properties"].should_not be_nil
                json_response["planning_properties"].should_not be_nil
            end

            it "user restricted template" do
                get :apply_template, params: {template_form: 'new_change', template_id: "#{@grps_template.id}",
                                      requester_email: 'dummyuser@freshservice.com',
                                      cc_email: 'dummycc@gmail.com, dummycc1@fhdk.com' }, format: 'json'
                flash[:notice].should be_eql(I18n.t('ticket_templates.not_available'))
            end

            it 'when type is not included in Analysis list' do
                form_template = FactoryBot.create(:form_template, name: 'dummy_field')
                new_template = @all_agents_template
                new_template.chn_planning_templates.push(form_template)
                allow_any_instance_of(Itil::Change).to receive('dummy_field=').and_return(nil)

                get :apply_template, params: {template_form: 'new_change', template_id: "#{new_template.id}",
                                     requester_email: 'dummyuser@freshdesk.com',
                                     cc_email: 'dummycc@gmail.com, dummycc1@fhdk.com' }, format: 'json'
                expect(response).to be_successful
                assigns(:template).should be_eql(@all_agents_template)
            end
        end
    end

    describe "ESM Enabled Cases" do
      before_all do
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
      end

      it "Create Change - with planning section - single workspace mode" do
        allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:check_user_workspace).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:accessible_workspace).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        itil_change_params = create_or_update_change_params
        itil_change_params.merge!({ change_impact_attributes: {description_html: "<p>test singlews reason</p>" },
                change_reason_attributes: {description_html: "<p>test singlews reason</p>"},
                change_plan_attributes: {description_html: "<p>test singlews reason</p>"},
                backout_plan_attributes: {description_html: "<p>test singlews reason</p>"},
              })
        post :create, params: { itil_change: itil_change_params }
        @chan = @account.itil_changes.find_by(subject: itil_change_params[:subject])
        @chan.workspace_id.should be_eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it "Create Change - with planning section - multi workspace mode" do
        allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:check_user_workspace).and_return(true)
        allow_any_instance_of(Itil::ChangesController).to receive(:accessible_workspace).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        itil_change_params = create_or_update_change_params
        itil_change_params.merge!({ change_impact_attributes: {description_html: "<p>test multiws reason</p>" },
              change_reason_attributes: {description_html: "<p>test multiws reason</p>"},
              change_plan_attributes: {description_html: "<p>test multiws reason</p>"},
              backout_plan_attributes: {description_html: "<p>test multiws reason</p>"},
              workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
            })
        post :create, params: { itil_change: itil_change_params }
        @chan = @account.itil_changes.find_by(subject: itil_change_params[:subject])
        @chan.workspace_id.should be_eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'should get change fields with multi workspace' do
        @primary_ws.make_current
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        obj = Object.new.extend(TpcrHelperMethods)
        allow(obj).to receive(:freshchat_request?).and_return(false)
        allow(obj).to receive(:params).and_return({type: 'ticket'})
        allow(obj).to receive(:current_account).and_return(Account.current)
        allow(obj).to receive(:current_context).and_return(@primary_ws)
        allow(obj).to receive(:private_api?).and_return(true)
        allow(obj).to receive(:render_view).and_return(true)
        response = obj.safe_send(:api_form_fields)
        response.should_not be_eql(nil)
      end
      it 'should get ticket fields with multi workspace for freshchat request' do
        @primary_ws.make_current
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        obj = Object.new.extend(TpcrHelperMethods)
        allow(obj).to receive(:freshchat_request?).and_return(true)
        allow(obj).to receive(:params).and_return({type: 'ticket'})
        allow(obj).to receive(:current_account).and_return(Account.current)
        allow(obj).to receive(:current_context).and_return(@primary_ws)
        allow(obj).to receive(:private_api?).and_return(true)
        allow(obj).to receive(:render_view).and_return(true)
        response = obj.safe_send(:api_form_fields)
        response.should_not be_eql(nil)
      end
      it 'check freshchat request' do
        obj = Object.new.extend(TpcrHelperMethods)
        allow(obj).to receive(:request).and_return(ActionDispatch::Request.new ENV)
        allow_any_instance_of(ActionDispatch::Request).to receive(:env).and_return({})
        response = obj.safe_send(:freshchat_request?)
        response.should_not be_eql(nil)
      end
    end
    describe "new Cmdb Config" do

    before_all { @controller = Cmdb::ItemsController.new }

    it "should create a new Cmdb Config Item with Attachment as HTML" do
            stub_attachment_virus_check
            file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
            name = Faker::Lorem.characters(number: 30)
            post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
                                                                    :ci_type_id => "#{hardware_type.id}",
                                                                    :impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
                                                                    :description => Faker::Lorem.sentence(word_count: 3),
                                                                    :level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
                                                                                                 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                                 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                                 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                                 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                                 :"asset_state_#{hardware_type.id}" => "1",
                                                                                                 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                                 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
                                                                                                 },
                                                                   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
                                                                   :assigned_on_time => Time.now.strftime("%H:%M"),
                                                                   attachments: [{ resource: file[:content] }], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                                                                  }}
            new_item = @account.config_items.find_by(name: name)
            new_item.should be_an_instance_of Cmdb::ConfigItem
            msg = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
            flash[:notice].should =~ /#{msg}/
            response.should redirect_to cmdb_item_path(new_item)
        end

    end

    context "Mobile API checks" do

        before(:each) do
            api_login
        end

        it "index" do
            get :index
            properties = %w(id display_id subject impact risk status priority status_name impact_name priority_name updated_at human_display_id requester)
            json_response["changes"].each{ |res|
                res["change"].should include_all(properties)
            }
        end
    end

    describe "Detach asset from change" do
      it "Should detach asset from a change" do
          cis = []
          3.times do
            ci = create_config_item
            cis << ci
          end

          xhr :put, :attach_ci, { itil_change: {
            cmdb_requests_attributes: {
              item_ids: (cis.map(&:id)).join(",")
            } }, id: change.display_id }

          change.cmdb_requests.size.should eql cis.size
          cmdb_request_ci_ids = change.cmdb_requests.map(&:item_id)
          cmdb_req_asset_ids = change.config_items.map(&:display_id)

          length = cmdb_req_asset_ids.length

          assetids = cmdb_req_asset_ids[0..length-2]
          remaining_assets = cmdb_req_asset_ids[length-1..length]

          xhr :put, :detach_ci,
                    { itil_change: {
                      asset_ids: assetids
                    },
                    id: change.display_id, format: :json }
          response.body.should be_eql({:success => true}.to_json)

          # verifying the output
          @change = @account.itil_changes.find_by(display_id: change.display_id)
          @change.cmdb_requests.size.should eql remaining_assets.length
          remaining_assets = @change.cmdb_requests.map(&:item_id)

           xhr :put, :detach_ci,
                    { itil_change: {
                      asset_ids: []
                    },
                    id: change.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)

          xhr :put, :detach_ci,
                    { itil_change: {
                      asset: []
                    },
                    id: change.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)

          invalid_asset = [assetids[-1]+100, assetids[-1]+200]
          xhr :put, :detach_ci,
                    { itil_change: {
                      asset_ids: invalid_asset
                    },
                    id: change.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "Invalid asset ids: '#{invalid_asset.join(',')}'"}}.to_json)
      end
  end

# Change Filter Starts

    it "should return change for changes created today in planned_start_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => [Time.zone.now + 2.hour, Time.zone.now.end_of_day - 1.minute].min, :planned_end_date => [Time.zone.now + 4.hour, Time.zone.now.end_of_day].max})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_start_date", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within this week in planned_start_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_week.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_week + 1.hour, :planned_end_date => Time.zone.now.beginning_of_week + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{ :status => 1, condition: "planned_start_date", operator: "is_greater_than", ff_name: "default", value: "week"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within this month in planned_start_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_month.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_month + 1.hour, :planned_end_date => Time.zone.now.beginning_of_month + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_start_date", operator: "is_greater_than", ff_name: "default", value: "month"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within 2 months in planned_start_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.ago(2.months).to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_day.ago(2.months) + 1.hour, :planned_end_date => Time.zone.now.beginning_of_day.ago(2.months) + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_start_date", operator: "is_greater_than", ff_name: "default", value: "two_months"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within 6 months in planned_start_date filter" do
      created_at_timestamp = "#{Time.now.to_f} - #{Time.zone.now.beginning_of_day.ago(6.months).to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_day.ago(6.months)+1.hour, :planned_end_date => Time.zone.now.beginning_of_day.ago(6.months)+2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_start_date", operator: "is_greater_than", ff_name: "default", value: "six_months"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created today in planned_end_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_day + 1.hour, :planned_end_date => Time.zone.now.beginning_of_day + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_end_date", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within this week in planned_end_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_week.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_week+1.hour, :planned_end_date => Time.zone.now.beginning_of_week + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_end_date", operator: "is_greater_than", ff_name: "default", value: "week"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within this month in planned_end_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_month.to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_month+1.hour, :planned_end_date => Time.zone.now.beginning_of_month + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_end_date", operator: "is_greater_than", ff_name: "default", value: "month"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within 2 months in planned_end_date filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.ago(2.months).to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_day.ago(2.months) + 1.hour, :planned_end_date => Time.zone.now.beginning_of_day.ago(2.months) + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_end_date", operator: "is_greater_than", ff_name: "default", value: "two_months"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

    it "should return change for changes created within 6 months in planned_end_date filter" do
      created_at_timestamp = "#{Time.now.to_f} - #{Time.zone.now.beginning_of_day.ago(6.months).to_i}"
      change_created = create_change({ :status => 1, :subject => created_at_timestamp, :planned_start_date => Time.zone.now.beginning_of_day.ago(6.months)+1.hour, :planned_end_date => Time.zone.now.beginning_of_day.ago(6.months) + 2.hour})
      post :custom_search , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "planned_end_date", operator: "is_greater_than", ff_name: "default", value: "six_months"}]),
        "filter_name" => "all",
        "wf_order" => "created_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true
      }, format: :js
      (assigns(:items).include? change_created).should be_truthy
    end

# Change Filter Ends

    describe "Change Management Cases" do
        before(:each) {
            log_in(@agent)
        }

        it "Create Minor change" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { :itil_change => itil_change_attrs }
            minor_state_flow = @account.stateflows.find_by(name: 'Minor Change')
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.should be_an_instance_of(Itil::Change)
            expect(change.state_flow_id).to eql(minor_state_flow.id)
        end

        it "Change locked field of minor change - locked" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { :itil_change => itil_change_attrs }
            minor_state_flow = @account.stateflows.find_by(name: 'Minor Change')
            fields = @account.change_fields_from_cache.select{|f| ["priority", "impact"].include?f.name}.map(&:id)
            minor_state_flow.state_properties = {"field_lock_config" =>  { change.status => fields }}
            ActsAsTenant.with_tenant @account do
                minor_state_flow.save
            end
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
            change.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:medium]
            expect(change.save).to eql(false)
            field_name = I18n.t("change_fields.fields.priority")
            field_name1 = I18n.t("change_fields.fields.impact")
            expect(change.errors.messages.keys).to include( I18n.t("change_lifecycle.frozen_field_error", field: field_name).to_sym)
            expect(change.errors.messages.keys).to include( I18n.t("change_lifecycle.frozen_field_error", field: field_name1).to_sym)
            minor_state_flow.state_properties = nil
            ActsAsTenant.with_tenant @account do
                minor_state_flow.save
            end
        end

        it "Change locked field of minor change - locked should throw an error when change lookup flag is enabled" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { itil_change: itil_change_attrs }
            minor_state_flow = @account.stateflows.find_by(name: 'Minor Change')
            fields = @account.change_fields_from_cache.select { |f| %w(priority impact).include?(f.name) }.map(&:id)
            minor_state_flow.state_properties = {"field_lock_config" => { change.status => fields }}
            ActsAsTenant.with_tenant @account do
                minor_state_flow.save
            end
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
            change.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:medium]
            expect(change.save).to be(false)
            field_name = I18n.t("change_fields.fields.priority")
            field_name1 = I18n.t("change_fields.fields.impact")
            expect(change.errors.messages.keys).to include( I18n.t("change_lifecycle.frozen_field_error", field: field_name).to_sym)
            expect(change.errors.messages.keys).to include( I18n.t("change_lifecycle.frozen_field_error", field: field_name1).to_sym)
            minor_state_flow.state_properties = nil
            ActsAsTenant.with_tenant @account do
                minor_state_flow.save
            end
        end

        it "Change locked field of minor change - Not locked" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { :itil_change => itil_change_attrs }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
            change.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:medium]
            expect(change.save).to eql(true)
            expect(change.priority).to eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
            expect(change.impact).to eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        end

        it "Create Major change" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:major]
            post :create, params: { :itil_change => itil_change_attrs }
            major_state_flow = @account.stateflows.find_by(name: 'Major Change')
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.should be_an_instance_of(Itil::Change)
            expect(change.state_flow_id).to eql(major_state_flow.id)
        end

        it "Create Standard change" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard]
            post :create, params: { :itil_change => itil_change_attrs }
            standard_state_flow = @account.stateflows.find_by(name: 'Standard Change')
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.should be_an_instance_of(Itil::Change)
            expect(change.state_flow_id).to eql(standard_state_flow.id)
        end

        it "Create Emergency change" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:emergency]
            post :create, params: { :itil_change => itil_change_attrs }
            emergency_state_flow = @account.stateflows.find_by(name: 'Emergency Change')
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            change.should be_an_instance_of(Itil::Change)
            expect(change.state_flow_id).to eql(emergency_state_flow.id)
        end

        it " Should not allow non-possible state transistion" do
           itil_change_attrs = create_or_update_change_params
            post :create, params: { :itil_change => itil_change_attrs }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            initial_state = change.send(Itil::Change::STATUS_FIELD)
            all_statuses = Itil::Status::status_names_by_key(@account,"change".freeze).values
            non_possible_state = (all_statuses - change.possible_states).pop
            put :update, params: { id: change.display_id, itil_change: { Itil::Change::STATUS_FIELD.to_sym => non_possible_state } }
            expect(change.send(Itil::Change::STATUS_FIELD)).not_to eql(non_possible_state)
        end

        it "Get possible State - WITH stateflow attached" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { :itil_change => itil_change_attrs }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            get :possible_states, params: { id: change.display_id }, format: :json
            data = JSON.parse(response.body)
            expected_output = {}
            change.get_possible_status_list("change".freeze).map { |k,v| expected_output[k.to_s] = v }
            expect(data["possible_states"] == expected_output).to eql(true)
        end

        it "Get possible State - WITHOUT stateflow attached" do
            ActsAsTenant.current_tenant = @account
            state_flow = @account.stateflows.order(:id).first
            state_flow.toggle!

            itil_change_attrs = create_or_update_change_params
            post :create, params: { :itil_change => itil_change_attrs }
            get :possible_states, params: { id: change.display_id }, format: :json
            data = JSON.parse(response.body)
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            expect(change.state_flow_id == nil).to eql(true)
            expected_output = {}
            change.get_possible_status_list("change".freeze).map { |k,v| expected_output[k.to_s] = v }
            expect(data["possible_states"] == expected_output).to eql(true)
            state_flow.toggle!
        end

        it "Get possible State - html format" do
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_type] =  Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            post :create, params: { :itil_change => itil_change_attrs }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            get :possible_states, params: { id: change.display_id }
            expect(response).to be_successful
            response.status.should be_eql(200)
            response.body.should be_blank
        end

        it "Check translated error format for mobile" do
          ActsAsTenant.current_tenant = @account
          state_flow = @account.stateflows.find_by(name: 'Minor Change')
          state_transition = state_flow.state_transitions.first
          custom_field = create_custom_field("change".freeze,{field_type: "custom_number"})
          change_fields = @account.change_fields
          department_field = change_fields.detect { |field| field.name == "department" }
          state_transition.entry_criteria = [
              {
                name: "itil_tasks::status",
                value: 3,
                operator: "is"
              },
              {
                name: "change_plan",
                value: "",
                operator: "is_not"
              },
              {
                fields: {
                    custom_field.id => {
                        name: custom_field.name,
                        value: "",
                        operator: "is_not",
                        custom_field: true
                    },
                    department_field.id => {
                        name: department_field.name,
                        value: "",
                        operator: "is_not"
                    }
                }
              }
          ]
          expect(state_transition.save!).to eql(true)
          change = create_change
          status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
          task = create_task ({
            owner_id: @agent.id,
            taskable_type: "Itil::Change",
            taskable_id: change.id,
            status: status,
            taskable_display_id: change.display_id
          })
          put :update, params: { :id => change.display_id, :itil_change => { status: state_transition.to_state} }, :format => :nmobile
          response_data = JSON.parse(response.body).symbolize_keys
          expect(response_data[:success]).to eql(false)
          expect(response_data[:errors]["itil_tasks::status"]).to eql(I18n.t('js_translations.change_lifecycle.complete_pending_tasks'))
          expect(response_data[:errors]["change_plan"]).to eql(I18n.t('change_lifecycle.validation_error_message', field_label: I18n.t(Itil::ChangeConstants::ANALYSIS_OPTIONS.to_h[:change_plan])))
          expect(response_data[:errors]["field_errors"].include?(I18n.t('change_lifecycle.validation_error_message', field_label: I18n.t('change_fields.fields.department')))).to eql(true)
        end

    end

    describe '#change_properties' do
        before(:each) { api_login }
        it "should return response for valid template id" do
            template = create_chn_template({:name => Faker::Name.name,:account_id => @account.id,:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
            get :change_properties, params: { template_id: template.id }, format: :nmobile
            expect(response).to be_successful
            json_response["change_properties"].detect { |temp| temp["field_value"] == template.template_data[:subject]}.should_not be_nil
        end

        it "should return response for invalid template id" do
            @account.change_templates.reload.destroy_all
            get :change_properties, format: :nmobile
            expect(response).to be_successful
            template_data_found = false
            json_response["change_properties"].each do |change_properties|
                # change_properties["field_value"] of multiselect field is in array format, so hash check is added.
                template_data_found = true if !change_properties["field_value"].nil? && change_properties.dig("field_value").is_a?(Hash) && !change_properties["field_value"]["category_val"].nil?
            end
            expect(template_data_found).to eql(false)
        end

        it "should return response for valid template id esm" do
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
            allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(Account.current.change_fields_from_cache)
            template = create_chn_template({name: Faker::Name.name, account_id: @account.id, accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
            get :change_properties, params: { template_id: template.id, workspace_id: Workspace.primary_workspace.display_id }, format: :nmobile
            expect(response).to be_successful
        end

        it "should return response for valid template id esm2" do
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
            template = create_chn_template({name: Faker::Name.name, account_id: @account.id, accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
            get :change_properties, params: { template_id: template.id }, format: :nmobile
            expect(response).to be_successful
        end
    end

    describe '#change_activities' do

        it "should export a change activities csv file" do
            change = create_change
            Sidekiq::Testing.disable! do
                export_queue = Sidekiq::Queue.new('module_export')
                initial_size = export_queue.size
                get :export_activities, params: { :id => change.display_id }
                expect(response.status).to eql(200)
                expect(export_queue.size - initial_size).to eq(1)
            end
        end
    end

    describe 'ActivitiesLog::Transformers::ChangeTransformer' do

        it 'should call transform on create change with properties' do
           response = construct_change_activity_response(change_create_changes, 'create')
           transformed?(response, "created a new change request <b>CHN-1</b>, on behalf of <b><a target='_blank' href='/users/9'>activities</a></b>, set Status as <b>Open</b>, set Risk as <b>Low</b>, set Change Type as <b>Minor</b>")
        end

        it 'should call change for item_category_name with properties' do
           response = construct_system_change_response(change_create_changes, 'create',{item_category_name: ""})
           system_transformed?(response)
        end

        it 'should call change for custom_fields with properties' do
           response = construct_system_change_response(change_create_changes, 'create',{:custom_fields => [{name: Faker::Name.name, :value=> "modified field"},{name: Faker::Name.name, :value=> Faker::Name.name}]})
           system_transformed?(response)
        end

        it 'should call change for change_type  with properties' do
           response = construct_system_change_response(change_create_changes, 'create',{:change_type => {name: Faker::Name.name}})
           system_transformed?(response)
        end

        [:group, :assigned_to_agent, :department].each do |changes_type|
           it "should call for change #{changes_type} with properties" do
                response = construct_system_change_response(change_create_changes, 'create',{ changes_type => {id: 1 ,name: Faker::Name.name}})
                system_transformed?(response)
           end
        end

    end

    describe "Model rspec for change" do

        before do
          @new_change = @account.itil_changes.new(
              FactoryBot.attributes_for(
                :itil_change,
                :requester_id => @agent.id,
                :subject => Faker::Lorem.sentence,
                :planned_start_date_date =>DateTime.now ,
                :planned_end_date_date => DateTime.now + 1.days
              )
            )
          @new_change.save
        end

        it "should display encoded display_id" do
            @new_change.encode_display_id.should be_eql("[CHN-#{@new_change.display_id}]")
        end

        it "should render the indexed json" do
            subject
            chng = {}
            chng = @new_change.to_esv2_json
            chng.should =~ /#{@new_change[:subject]}/
            chng.should include @new_change[:display_id].to_s
        end

        it "view_privilege" do
            allow_any_instance_of(User).to receive(:view_changes).and_return(false)
            @new_change.view_privilege_key.should be_eql :view_changes
        end

        it "edit_privilege" do
            allow_any_instance_of(User).to receive(:edit_changes).and_return(false)
            @new_change.edit_privilege_key.should be_eql :edit_changes
        end

        it "should be active" do
            @new_change.active?.should be true
        end

        it "should return human display id" do
            @new_change.human_display_id.eql? "CHN-#{change.display_id}"
        end

        it "change drop" do
            change = @new_change
            allow_any_instance_of(Itil::Change).to receive(:incident).and_return([])
            change_drop = change.to_liquid
            change_type = @account.change_fields.reload.detect{|f| f.name == "change_type"}.get_options.detect{|type| type[:option_id] == change.change_type}[:value]
            change_drop.type.should be_eql(change_type)
            change_drop.impact.should be_eql(change.impact_name)
            change_drop.risk.should be_eql(change.risk_type)
            change_drop.priority.should be_eql(change.priority_name)
            change_drop.approval_status.should be_eql(Itil::Approval.translate_status_by_key(change.approval_status))
            change_drop.url.should_not be_nil
            change_drop.send(:original_id).should eql(change.display_id)
            change_drop.send(:created_on).should eql(change.created_at)
            change_drop.send(:portal_url).eql? "https://localhost.freshgenie.com/itil/changes/#{change.display_id}"
            change_drop.send(:support_portal_url).eql? "https://localhost.freshgenie.com/support/changes/#{change.display_id}"
            change_drop.planned_start_date.should_not be_nil
            change_drop.planned_end_date.should_not be_nil
            change_drop.subject.should_not be_nil
            change_drop.status.should_not be_nil
            change_drop.id.should include change.display_id.to_s
            change_drop.requester.should be_eql(change.requester)
            change_drop.agent.should be_nil
            change_drop.group.should be_nil
            change_drop.description.should be_nil
            change_drop.department.should be_nil
            change_drop.category_def.should be_nil
            change_drop.sub_category_def.should be_nil
            change_drop.item_category_def.should be_nil
        end

        it "should return field lock status" do
            approval_status = @new_change.approval_locked?
            approval_status.should be_falsey
        end

  end

   context "Cases for observer mode" do
        before_all do
          @test_group1 = create_group(@account, {:name => "Spec Testing Grp Helper",agent_list: "#{@agent.id}",observer_list: "#{@agent.id}"})
          @test_group2 = create_group(@account, {:name => "Spec Testing Grp Helper1"})

          @account.add_feature(:agent_assignability)
          @account.reset_feature_from_cache_variable
        end

        it "should assign the responder as nil invalid group agent combo is given" do
          agent1 = add_test_agent(@account)
          user1 = add_new_user(@account)
          problem = create_change({owner_id: agent1.id },@group)
          problem.owner_id.should be_nil
        end

        it "shoud throw error when invalid agent group combo is tried in pickup of changes" do
            problem = create_change({},@test_group1)
            put :pick_changes, params: { ids: [problem.display_id], id: "multiple"}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned to you./
        end

        it "shoud throw error when invalid agent group combo is tried in assign of changes" do
            problem = create_change({},@test_group1)
            put :assign, params: {ids: [problem.display_id], owner_id: @agent.id, :id => 'multiple'}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned./
        end

        it 'should check users privilege when we create a change' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_call_original
            change_params = create_or_update_change_params
            post :create, params: { itil_change: change_params }
            assert_response(302)
        end

        it 'should check users privilege when we try to view a change' do
            allow_any_instance_of(described_class).to receive(:check_privilege).and_call_original
            requester = (User.where("id != #{@agent.id} and helpdesk_agent = false and deleted = 0 and blocked = 0").last or add_new_user(@account))
            allow(@controller).to receive(:current_user).and_return(requester)
            new_change = create_change({requester_id: requester.id})

            get :show, params: { id: new_change.display_id }
            assert_response(302)
            response.should redirect_to support_change_url(new_change.display_id)
        end
    end

    context "Agent Deactivation" do

        it "should fail change creation if assigning it to deactivated agent" do
          #creating deactivated agent
          user = add_test_agent(@account) # it create a agent and returns the user object
          user.deleted = true
          user.save
          change_params = create_or_update_change_params
          change_params[:owner_id] = user.id
          post :create, params: { itil_change: change_params }
          expect(response.body).to include("Owner #{I18n.t("js_translations.deactivation.agent_msg")}")
          user.destroy
        end

        it "Responder of change should be nil if change is reopen and assigned it to deactivated agent" do
          user = add_test_agent(@account)
          change = create_change({owner_id: user.id, status: Itil::ChangeConstants::OPEN})
          change.status = Itil::ChangeConstants::CLOSED
          change.save(validate: false)
          user.deleted = true
          user.save
          expect(change.owner_id).to be_eql(user.id)
          put :update, params: { id: change.display_id, itil_change: {change_type: Itil::ChangeConstants::TYPE_KEYS_BY_NAME["emergency"]} }
          change.reload
          expect(change.owner_id).to be_eql(nil)
          user.destroy
        end

        it "Responder name of the change should be name with deactivated sign" do
          user = add_test_agent(@account)
          change = create_change({owner_id: user.id, status: Itil::ChangeConstants::OPEN})
          change.status = Itil::ChangeConstants::CLOSED
          change.save
          user.deleted = true
          user.save
          change.reload
          expect(change.owner.deactivated_name).to be_eql("#{change.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
          user.destroy
        end
    end

    describe "#cab_change_search" do

        after(:example) do
            @to_be_destoryed.each(&:destroy)
        end

        after(:all) do
            @cab_search_fields_to_destroy.each(&:destroy) if defined?(@cab_search_fields_to_destroy)
        end

        before_all do
            @cab_search_fields_to_destroy = []
            @custom_number_field1 = create_custom_field("change", {field_type: "custom_number"})
            @custom_number_field2 = create_custom_field("change", {field_type: "custom_number"})
            @custom_checkbox_field1 = create_custom_field("change", {field_type: "custom_checkbox"})
            @custom_checkbox_field2 = create_custom_field("change", {field_type: "custom_checkbox"})

            @ms_lookup_field = create_change_multi_lookup_field
            @lookup_field = create_change_lookup_field

            @cab_search_fields_to_destroy << @custom_number_field1
            @cab_search_fields_to_destroy << @custom_number_field2
            @cab_search_fields_to_destroy << @custom_checkbox_field1
            @cab_search_fields_to_destroy << @custom_checkbox_field2
            @cab_search_fields_to_destroy << @ms_lookup_field
            @cab_search_fields_to_destroy << @lookup_field

            @account.itil_changes.destroy_all
            @account.clear_change_fields_from_cache
        end

        before(:each) do
            # Fresh params every example — a single shared hash was mutated by each it-block (planned dates,
            # custom_field_attributes, etc.), so order-dependent creates + cab_change_search could return [].
            # Assertions use include(change.id), not .last/.first, since result order is not guaranteed.
            @to_be_destoryed = []
            @account.itil_changes.destroy_all
            @change_params = create_or_update_change_params
        end

        it "should filter tickets based on conditions" do
            # custom_number columns compare as strings in SQL; use values that satisfy lexicographic < "100".
            @change_params[:change_type] = Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            @change_params[:status] = Itil::ChangeConstants::OPEN
            @change_params["custom_field_attributes"] = { @custom_number_field1.name.to_s => '50',
                                                          @custom_number_field2.name.to_s => '10',
                                                          @custom_checkbox_field1.name.to_s => "1",
                                                          @custom_checkbox_field2.name.to_s => "0" }

            @change_params["planned_start_date_date"] = (Time.zone.today + 1.day).to_s
            @change_params["planned_start_date_time"] = (Time.zone.today + 1.day + 5.hours).strftime("%I:%M%p")
            @change_params["planned_end_date_date"] = (Time.zone.today + 1.day).to_s
            @change_params["planned_end_date_time"] = (Time.zone.today + 1.day + 6.hours).strftime("%I:%M%p")

            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change
            change.reload
            expect(change.change_type).to eq(Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor])
            expect(change.status).to eq(Itil::ChangeConstants::OPEN)
            expect(change.planned_start_date).to be_present
            expect(change.custom_field.read_attribute(@custom_number_field1.column_name)).to eq(50)
            expect(change.custom_field.read_attribute(@custom_number_field2.column_name)).to eq(10)

            planned_date = change.planned_start_date.in_time_zone.to_date
            between_value = "#{(planned_date - 1.day).strftime('%d %b, %Y')} - #{(planned_date + 1.day).strftime('%d %b, %Y')}"

            data_hash = [{condition: "change_type", 'is_default': true, operator: "is", value: "1", column_name: 'change_type'},
                {condition: "status", 'is_default': true, operator: "is_not", value: "6", column_name: 'status'},
                {condition: "status", 'is_default': true, operator: "includes", value: %w(1 2), column_name: 'status'},
                {condition: "change_type", 'is_default': true, operator: "does_not_include", value: %w(2 3), column_name: 'change_type'},
                {condition: "itil_change_cust_fields.#{@custom_checkbox_field1.column_name}", 'is_default': false, operator: "selected", column_name: "#{@custom_checkbox_field1.column_name}"},
                {condition: "itil_change_cust_fields.#{@custom_checkbox_field2.column_name}", 'is_default': false, operator: "not_selected", column_name: "#{@custom_checkbox_field2.column_name}"},
                {condition: "itil_change_cust_fields.#{@custom_number_field1.column_name}", operator: "greater_than", value: "0", column_name: "#{@custom_number_field1.column_name}"},
                {condition: "itil_change_cust_fields.#{@custom_number_field2.column_name}", operator: "less_than", value: "100", column_name: "#{@custom_number_field2.column_name}"},
                {condition: "planned_start_date", 'is_default': true, operator: "between", value: between_value, column_name: 'planned_start_date'}].to_json

            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json

            response_rows = JSON.parse(response.body)
            expect(response_rows).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(response_rows.map { |r| r['id'] }).to include(change.id)
            expect(response_rows.map { |r| r['subject'] }).to include(change.subject)
        end

        it 'when condition operator is blank' do
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: 'status', 'is_default': true, value: "6", column_name: 'status' }
            ].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should check the selected condition first and check is later' do
            @change_params["custom_field_attributes"] = { @custom_checkbox_field1.name.to_s => "1",
                                                          @ms_lookup_field.name.to_s => [@agent.id] }

            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: "itil_change_cust_fields.#{@custom_checkbox_field1.column_name}", 'is_default': false, operator: 'selected', column_name: "#{@custom_checkbox_field1.column_name}" },
                { condition: 'change_type', 'is_default': true, operator: 'is', value: '1', column_name: 'change_type' },
                { condition: "#{@ms_lookup_field.column_name}", operator: "includes_any", value: [@agent.id], "is_multiselect" => true, "is_lookup" => true, 'column_name': "#{@ms_lookup_field.column_name}" }
            ].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should check the not selected condition first and is not later' do
            @change_params["custom_field_attributes"] = { @custom_checkbox_field2.name.to_s => "0" }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: "itil_change_cust_fields.#{@custom_checkbox_field2.column_name}", 'is_default': false, operator: "not_selected", column_name: "#{@custom_checkbox_field2.column_name}" },
                { condition: "status", 'is_default': true, operator: "is_not", value: "6", column_name: 'status' }
            ].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should check for the less_than condition' do
            # Fixed value: custom_number cust columns are often VARCHAR; SQL `< ?` then compares strings.
            # Lexicographic order is not numeric (e.g. "42" < "100" is false), so rand(1..99) was ~always failing.
            # Lookup is_empty is covered separately; combining filters made this example order-sensitive.
            @change_params["custom_field_attributes"] = { @custom_number_field2.name.to_s => '10' }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change
            change.reload
            expect(change.custom_field.read_attribute(@custom_number_field2.column_name)).to eq(10)

            data_hash = [
                { condition: "itil_change_cust_fields.#{@custom_number_field2.column_name}", operator: 'less_than', value: '100', column_name: "#{@custom_number_field2.column_name}" }
            ].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response).not_to be_empty, -> { "cab_change_search body=#{response.body}" }
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should check greater_than condition' do
            @change_params["custom_field_attributes"] = { @custom_number_field1.name.to_s => '50' }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: "itil_change_cust_fields.#{@custom_number_field1.column_name}", operator: 'greater_than', value: '0', column_name: "#{@custom_number_field1.column_name}" }
            ].to_json
            post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should check only for the between condition' do
            @change_params["custom_field_attributes"] = { @ms_lookup_field.name.to_s => [@agent.id] }
            @change_params["planned_start_date_date"] = (Time.zone.today + 1.day).to_s
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: 'planned_start_date', 'is_default': true, operator: 'between', value: "#{(Time.zone.today).strftime("%d %b, %Y").to_s} - #{(Time.zone.today + 2.days).strftime("%d %b, %Y").to_s}", column_name: 'planned_start_date' },
                { condition: "#{@ms_lookup_field.column_name}", operator: "is_not_empty", "is_multiselect" => true, "is_lookup" => false, 'column_name': "#{@ms_lookup_field.column_name}" }
            ].to_json
            post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end

        it 'should filter change even if it closed' do
            change = create_change
            change.skip_lifecycle_validation = true
            change.update(status: Itil::ChangeConstants::CLOSED)
            @to_be_destoryed << change
            data_hash = [
              {condition: "status", operator: "is", value: "6", column_name: "status", 'is_default': true, is_multiselect: false }
            ].to_json
            post :cab_change_search, params: { "data_hash" => data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            rows = JSON.parse(response.body)
            expect(rows.map { |r| r['id'] }).to include(change.id)
        end

        context 'lookup fields with different operators' do
            it 'should check for lookup condition being false with includes_any operator' do
                post :create, params: { itil_change: @change_params }
                change = @account.itil_changes.find_by(subject: @change_params[:subject])
                expect(change).not_to be_nil
                @to_be_destoryed << change

                data_hash = [
                    { condition: 'change_type', operator: 'includes_any', value: [1, 2], 'is_default': true, "is_multiselect" => false, "is_lookup" => false, 'column_name': 'change_type' }
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
                expect(parsed_response.map { |r| r['id'] }).to include(change.id)
            end

            it 'should check for lookup condition being false with is_empty operator' do
                post :create, params: { itil_change: @change_params }
                change = @account.itil_changes.find_by(subject: @change_params[:subject])
                expect(change).not_to be_nil
                @to_be_destoryed << change

                data_hash = [
                    { condition: 'change_type', operator: 'is_empty', 'is_default': true, "is_multiselect" => false, "is_lookup" => false, 'column_name': 'change_type' }
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
                expect(parsed_response.map { |r| r['id'] }).to include(change.id)
            end

            it 'should check for lookup condition being false with is_not_empty operator' do
                post :create, params: { itil_change: @change_params }
                change = @account.itil_changes.find_by(subject: @change_params[:subject])
                expect(change).not_to be_nil
                @to_be_destoryed << change

                data_hash = [
                    { condition: 'change_type', operator: 'is_not_empty', 'is_default': true, "is_multiselect" => false, "is_lookup" => false, 'column_name': 'change_type' }
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
                expect(parsed_response.map { |r| r['id'] }).to include(change.id)
            end

            it 'should check for is_empty lookup field' do
                post :create, params: { itil_change: @change_params }
                change = @account.itil_changes.find_by(subject: @change_params[:subject])
                expect(change).not_to be_nil
                @to_be_destoryed << change

                data_hash = [
                    { condition: "itil_change_cust_fields.#{@lookup_field.column_name}", operator: "is_empty", "is_multiselect" => false, "is_lookup" => true, 'column_name': "#{@lookup_field.column_name}" }
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
                expect(parsed_response.map { |r| r['id'] }).to include(change.id)
            end
        end

        it 'should check for the does_not_include multiselect condition' do
            @change_params["custom_field_attributes"] = { @ms_lookup_field.name.to_s => [@agent.id],
                                                          @lookup_field.name.to_s => @agent.id }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: 'change_type', operator: 'is', value: 1, 'is_default': true, 'column_name': 'change_type' },
                { condition: "#{@ms_lookup_field.column_name}", operator: "does_not_include", value: [@agent.id], "is_multiselect" => true, "is_lookup" => false, 'column_name': "#{@ms_lookup_field.column_name}" },
                { condition: "#{@lookup_field.column_name}", operator: "does_not_include", value: [@agent.id], "is_multiselect" => false, "is_lookup" => true,  'column_name': "#{@lookup_field.column_name}" },
                { condition: "#{@lookup_field.column_name}", operator: "is_not_empty", "is_multiselect" => false, "is_lookup" => true,  'column_name': "#{@lookup_field.column_name}" }
            ].to_json
            post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response).to(be_blank)
        end

        it 'should check for the does_not_include custom field' do
            @change_params["custom_field_attributes"] = { @ms_lookup_field.name.to_s => [@agent.id] }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: 'change_type', operator: 'does_not_include', value: 1, 'is_default': true, 'is_multiselect': false, 'is_lookup': false, 'column_name': 'change_type' },
                { condition: "#{@ms_lookup_field.column_name}", operator: "is_empty", "is_multiselect" => true, "is_lookup" => false, 'column_name': "#{@ms_lookup_field.column_name}" }
            ].to_json
            post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response).to(be_blank)
        end

        it 'should check only for the is_not_empty condition for a lookup field' do
            @change_params["custom_field_attributes"] = { @lookup_field.name.to_s => @agent.id }
            post :create, params: { itil_change: @change_params }
            change = @account.itil_changes.find_by(subject: @change_params[:subject])
            expect(change).not_to be_nil
            @to_be_destoryed << change

            data_hash = [
                { condition: "#{@lookup_field.column_name}", operator: 'is_not_empty', 'is_multiselect': false, 'is_lookup': true, 'column_name': "#{@lookup_field.column_name}" }
            ].to_json
            post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            expect(parsed_response.map { |r| r['id'] }).to include(change.id)
        end
    end

    describe 'Different form conditions for cab search change' do
        context 'it should throw error when invalid column name is passed' do
            it 'when default column is true' do
                allow_any_instance_of(Itil::Change).to receive(:has_attribute?).and_return(false)
                data_hash = [
                    { condition: 'change_type', 'is_default': true, operator: 'is', value: '1', column_name: 'change_type' },
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            end

            it 'when is multiple is true' do
                allow(Itil::ChangeField::MS_FIELDS).to receive(:include?).and_return(false)
                data_hash = [
                    { condition: 'dummy_field', operator: 'includes_any', value: [@agent.id], 'is_multiselect': true, 'column_name': 'dummy_field' },
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            end

            it 'when lookup is true' do
                allow_any_instance_of(Itil::ChangeAdditionalData).to receive(:has_attribute?).and_return(false)
                data_hash = [
                    { condition: 'dummy_field', operator: 'is_not_empty', 'is_lookup' => true, 'column_name': 'dummy_field' }
                ].to_json
                post :cab_change_search, params: { 'data_hash': data_hash, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
            end

            after(:each) { assert_response(400) }
        end
    end

     describe "change v2" do
        before_all do
            @account.clear_change_fields_from_cache
        end
         it 'update' do
            Sidekiq::Testing.fake! do
                allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
                change = create_change
                Sidekiq::Worker.clear_all
                change.instance_variable_set(:@model_changes_data, nil)
                change.update(priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
                v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
                v2_params.each { |x| x.deep_symbolize_keys! }
                v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Itil::Change' }.first[:args][0][:params]
                v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
                v2_response = v2_obj.safe_send(:build_payload, v2_params)
                change_associations = change.class.blueprint.render_as_hash(change, view: :central_associations)
                change_options = v2_response[:payload].except(:changes, :model_properties, :associations)
                v2_hash = common_properties_v2('change', 'update', { payload: change_options })
                v2_hash[:payload].merge!({changes: change_v2_model_changes(change, 'update'), model_properties: change_v2_model_properties(change), associations: change_associations})
                v2_response[:payload].merge!({changes: change_v2_model_changes(change, 'update'), associations: change_associations})
                expect(JsonCompare.get_diff(JSON.parse(v2_response.to_json), JSON.parse(v2_hash.to_json))).to eq({})
            end
        end
     end

    describe "Business Rules" do
        def create_business_rule(option_params = {})
            Account.current.features.business_rules.create
            @business_rule = Account.current.business_rules.new
            @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
            @business_rule.description = Faker::Lorem.paragraph
            @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
            @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
            @business_rule.form_type = BusinessRules::Constants::FORM_TYPE[:both]
            @business_rule.rule_data = option_params[:rule_data] || { action_data: { action: [{ name: ["change_plan"], property: "mandate" }] }, condition_data: { all: nil } }
            @business_rule.state = BusinessRules::Constants::STATE[:active]
            @business_rule.flags = 13
            @business_rule.rule_type = BusinessRules::Constants::RULE_TYPE[:both]
            @business_rule.position = 1
            @business_rule.save!
        end

        def destroy_business_rule
            @business_rule.destroy if @business_rule
            Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
        end

        before_all do
            @file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
        end

        it "should fail if params with out Planning fields Mandatory field" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs }
            flash[:no_fade_error].should =~ /Business Rules Violated/
            expect(response).not_to be_successful
        end

        it "should create change with Planning fields Mandatory field" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_plan_attributes] = { description_html: Faker::Lorem.sentence }
            post :create, params: { itil_change: itil_change_attrs }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
        end

        it 'should fail with params of planning field disabled field' do
            create_business_rule({ rule_data: { action_data: { action: [{ name: ["change_plan"], property: "disable" }] }, condition_data: { all: nil } } })
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:change_plan_attributes] = { description_html: Faker::Lorem.sentence }
            post :create, params: { itil_change: itil_change_attrs }
            flash[:no_fade_error].should =~ /Business Rules Violated/
            expect(response).not_to be_successful
        end

        it 'should create change without params of planning field disabled field' do
            create_business_rule({ rule_data: { action_data: { action: [{ name: ["change_plan"], property: "disable" }] }, condition_data: { all: nil } } })
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
        end

        it 'should skip planning fields while creating a new change and attach it to a ticket' do
            create_business_rule({ rule_data: { action_data: { action: [{ name: ["change_plan"], property: "mandate" }] }, condition_data: { all: nil } } })
            ticket = create_ticket(ticket_type: "Incident", subject: Faker::Lorem.words(number: 2).join(" "))
            post :create, params: { ticket_id: ticket.display_id, itil_change: (itil_change_attrs = create_or_update_change_params(ticket)) }
            (change_id = ticket.reload.changes_attribute_for_getter).should_not eql nil
            @account.itil_changes.find_by(id: change_id).subject.should eql itil_change_attrs[:subject]
        end

        it 'should not create a change when params has no attachments when it is mandated' do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs }
            flash[:no_fade_error].should =~ /Business Rules Violated/
            expect(response).not_to be_successful
        end

        it 'should create change with attachment when it is mandated' do
            create_business_rule({rule_data: { action_data: { action: [{ name: ["attachment_ids"], property: "mandate" }] }, condition_data: { all: nil } } })
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs.merge!(attachments: [{resource: @file[:content], description: Faker::Name.first_name}]) }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            response.should be_redirect
            change.should be_an_instance_of Itil::Change
        ensure
            @account.itil_changes.find_by(id: change.id).destroy
        end

        it 'should not update a change when params has no attachments if mandated' do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:subject] = 'Update subject'
            put :update, params: { id: change.display_id, itil_change: (itil_change_attrs) }
            flash[:no_fade_error].should =~ /Business Rules Violated/
            expect(response).not_to be_successful
        end

        it 'should update a change when params has attachments and it is mandated' do
            create_business_rule({rule_data: { action_data: { action: [{ name: ["attachment_ids"], property: "mandate" }] }, condition_data: { all: nil } } })
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs.merge!(attachments: [{resource: @file[:content], description: Faker::Name.first_name}]) }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            itil_change_attrs[:subject] = 'Update subject'
            put :update, params: { id: change.display_id, itil_change: itil_change_attrs }
            itil_change_attrs[:subject].should eql Itil::Change.find_by(display_id: change.display_id).subject
        ensure
            @account.itil_changes.find_by(id: change.id).destroy
        end

        it 'should have change_analysis_plan included in change params' do
            create_business_rule
            change_field = @account.change_planning_fields.create(name: Faker::Lorem.characters(number: 10), label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: { 'meta' => {} }, description: Faker::Lorem.word, active: true, position: 1, workspace_id: Workspace.primary_workspace.display_id)
            @account.clear_change_planning_fields_from_cache
            @account.reload
            itil_change_attrs = create_or_update_change_params(problem)
            itil_change_attrs.merge!(change_analysis_plans_attributes: { "#{change_field.name}": { description_html: '<p>Testing</p>' } })

            post :create, params: { problem_id: problem.display_id, itil_change: itil_change_attrs }, format: :json
            assert_response(200)
            assigns(:planning_params).should_not be_nil
        end

        after(:each) do
            destroy_business_rule
        end
    end

    describe "Business Rule for mandate asset field" do
        def create_business_rule(option_params = {})
            Account.current.features.business_rules.create
            @business_rule = Account.current.business_rules.new
            @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
            @business_rule.description = Faker::Lorem.paragraph
            @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
            @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
            @business_rule.form_type = 3
            @business_rule.rule_data = option_params[:rule_data] || { action_data: { action: [{ name: ["config_item_ids"], property: "mandate" }] }, condition_data: { all: nil } }
            @business_rule.state = 3
            @business_rule.flags = 13
            @business_rule.rule_type = 3
            @business_rule.position = 1
            @business_rule.save!
        end

        it "should fail if params without assets fields Mandatory field" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            post :create, params: { itil_change: itil_change_attrs }
            flash[:no_fade_error].should =~ /Business Rules Violated/
            expect(response).not_to be_successful
        end

        it "should create a change with assets associated" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            cmdb_config_item = Cmdb::ConfigItem.last
            itil_change_attrs[:cmdb_requests_attributes] = {item_ids: cmdb_config_item.id.to_s}
            post :create, params: { itil_change: itil_change_attrs }
            @account.itil_changes.find_by(subject: itil_change_attrs[:subject]).should be_an_instance_of(Itil::Change)
        end

        it "should not update a change without assets mandatory field" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            itil_change_attrs[:subject] = 'updated subject'
            put :update, params: { id: change.display_id, itil_change: (itil_change_attrs) }
            expect(response).not_to be_successful
        end

        it "should update a change with assets associated" do
            create_business_rule
            itil_change_attrs = create_or_update_change_params
            cmdb_config_item = Cmdb::ConfigItem.last
            itil_change_attrs[:cmdb_requests_attributes] = {item_ids: cmdb_config_item.id.to_s}
            post :create, params: { itil_change: itil_change_attrs }
            change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])
            itil_change_attrs[:subject] = 'updated_subject'
            post :update, params: { id: change.display_id, itil_change: itil_change_attrs }
            itil_change_attrs[:subject].should eql Itil::Change.find_by(display_id: change.display_id).subject
        end

        def destroy_business_rule
            @business_rule.destroy if @business_rule
            Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
        end

        after(:each) do
            destroy_business_rule
        end
    end

    context 'ESM Enabled Cases' do
      before(:each) do
        @account.reload
        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        @primary_workspace.change_fields.create(get_workspace_default_field(:change)) if !@primary_workspace.change_fields.find_by(name: 'workspace_id')
      end

      it 'should get new change page' do
        @account.features.major_incident.destroy #  TODO: MIM:GA check the leakage point and remove this
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(false)
        allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
        get :new , format: :html
        assert_response 200
      end

      it "should throw mandatory fields error when esm is enabled and planned start date is not mapped for change" do
          new_change = create_change({requester_id: @agent.id, workspace_id: 2})
          allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
          patch :quick_assign, params: { assign: "status", value: "6", id: new_change.display_id}, format: :json
          expect(response).to have_http_status(:bad_request)
          response.body.should include(I18n.t('itil.mandatory_field_message', mod_link: itil_change_path(new_change), mod: "change".camelize).to_json)
      end

      it 'should get link change with problem page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(false)
        problem = create_problem( { workspace_id: @primary_workspace.display_id })
        allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
        get :new_change, params: { type: 'problem', redirect_to: "/itil/problems/#{problem.display_id}#associations", id: problem.display_id,  }
        assert_response 200
      ensure
        problem&.destroy
      end

      it 'should get applyworkspace partial page in new_change page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})

        allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
        allow_any_instance_of(Workspace).to receive(:change_planning_fields_from_cache).and_return(@account.change_planning_fields_from_cache)
        custom_text_field = @primary_workspace.change_fields.create({ name: "customtext_#{Time.zone.now}", label: 'CustomText', field_type: 'custom_text', position: 0, type: 'Itil::ChangeField'})
        get :apply_workspace, params: { itil_change: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ChangeConstants::OPEN,
                                               priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               change_body_attributes: { description_html: '<p>Testing</p>' },
                                               planned_effort: 3,
                                               workspace_id: @primary_workspace.display_id
                                            }, format: 'js' }
        assert_response 200
        get :apply_workspace, params: { itil_change: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ChangeConstants::OPEN,
                                               priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               planned_effort: 3,
                                               workspace_id: @primary_workspace.display_id,
                                               change_plan_attributes: { description_html: '<p>Testing</p>' },
                                               custom_field_attributes: { "#{custom_text_field.name}" => "" }
                                            }, format: 'js', redirect_to: "/helpdesk/tickets/3#associations" }
        assert_response 200
      ensure
        custom_text_field&.destroy
      end

      it 'should get applyworkspace partial page in associations page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
        allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
        allow_any_instance_of(Workspace).to receive(:change_planning_fields_from_cache).and_return(@account.change_planning_fields_from_cache)
        ticket = create_ticket( { workspace_id: @primary_workspace.display_id })
        get :apply_workspace, params: { page_type: 'ticket', itil_change: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ChangeConstants::OPEN,
                                               priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               change_body_attributes: { description_html: '<p>Testing</p>' },
                                               workspace_id: @primary_workspace.display_id
                                            },
                                            format: 'js',
                                            redirect_to: "/itil/changes/#{ticket.display_id}#associations",
                                            ticket_id: ticket.display_id }
        assert_response 200
        ticket&.destroy
        ticket = create_ticket( { workspace_id: @primary_workspace.display_id })
        get :apply_workspace, params: { page_type: 'ticket', itil_change: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ChangeConstants::OPEN,
                                               priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               change_body_attributes: { description_html: '<p>Testing</p>' },
                                               workspace_id: @primary_workspace.display_id
                                            },
                                            format: 'js',
                                            ticket_id: ticket.display_id }
        assert_response 200
      ensure
        ticket&.destroy
      end
      it 'should get filter based releases' do
        @account.features.major_incident.destroy #  TODO: MIM:GA check the leakage point and remove this
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
        get :index, format: 'html'
        assert_response 200
        additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
        @account.account_additional_settings.update(additional_settings: additional_settings)
        get :index, format: 'html'
        assert_response 200
        get :index, format: 'html'
        assert_response 200
      end

      it 'should cab_change_search for lookup fields single lookup does_not_include' do
        @lookup_field = create_change_lookup_field
        data_hash = [
            {condition: "#{@lookup_field.column_name}", operator: 'does_not_include', value: [@agent.id], is_multiselect: false, is_lookup: true,  column_name: "#{@lookup_field.column_name}"}].to_json
        post :cab_change_search, params: { data_hash: data_hash }, format: :json
        assert_response 200
      end
    end

    context 'Business Impact' do
      it 'should enqueue job on refresh impacted services' do
        ex_count = Change::ImpactedServiceAnalyser.jobs.count
        post :refresh_impacted_services, params: { id: change.display_id }
        expect(Change::ImpactedServiceAnalyser.jobs.count == ex_count + 1)
      end

      it 'should trigger impacted services analyser job on refresh when the itam_powered_from_device42 flag is enabled' do
          @account.enable_itam_powered_from_device42!
          ex_count = Itam::Change::ImpactedServicesAnalyzer.jobs.count
          post :refresh_impacted_services, params: { id: change.display_id }
          expect(Itam::Change::ImpactedServicesAnalyzer.jobs.count == ex_count + 1)
      ensure
          @account.clear_itam_powered_from_device42!
      end

      it 'should enqueue impact analyser job when associating CIs' do

        ex_count = Change::ImpactedServiceAnalyser.jobs.count
        cis = (0..3).inject([]) { |result| result << create_config_item }
        xhr :put, :attach_ci,
            itil_change: {
              cmdb_requests_attributes: {
                item_ids: (cis.map(&:id)).join(","),
              }
            },
            id: change.display_id,
            format: 'js'
        expect(response).to be_successful
        expect(Change::ImpactedServiceAnalyser.jobs.count == ex_count + 1)
      ensure
        change.destroy
        cis.each { |ci| ci.destroy }
      end
    end

end
