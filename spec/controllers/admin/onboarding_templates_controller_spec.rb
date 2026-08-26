require 'spec_helper'

describe Admin::OnboardingTemplatesController do
  include EmployeeOnboardingHelper
  include Catalog::ItemHelper
  include APIAuthHelper
  include WorkspacesHelper
  include TicketHelper

    setup :activate_authlogic

    before(:each) do
      login_admin
    end

    before_all do
      @account.make_current
      @account.reload.features.employee_onboarding.create
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kits(@account)
      @tmp_name = "Test Template"
      @parent_template = ob_parent_template || create_onboarding_template({:name => @tmp_name}, true)
      @template = create_onboarding_template({:name => "Child Template"})
    end

    describe "CRUD OPERATIONS" do

      context "POSITIVE CASES" do
        it "index" do
          get :index, :format => "json"
          expect(response).to be_successful_with_body(/Child Template/)
        end

        it "new" do
          get :new, :format => "json"
          expect(response).to be_successful
        end

        it "edit" do
          delete_all_actors_with_forms
          create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
          stub_private_api
          get :edit, :format => "json", params: { id: @template.id }
          expect(response).to be_successful_with_body(/#{@template.name}/)
        end

        it "create" do
          tmp_name = Faker::Name.name
          ob_template_params =  onboarding_template_params({:name => tmp_name})
          post :create, params: ob_template_params, format: "json"
          expect(response).to be_successful
          template = @account.onboarding_templates.find_by(name: tmp_name)
          template.should_not be_nil
        end

        it "update" do
          field_ids = [@account.reload.employee_onboarding_form.form_data[:fields].keys.sample.dup].compact
          item_ids = get_fresh_item_ids
          put :update, params: onboarding_template_params({:field_ids => field_ids, :item_ids => item_ids}).merge({:id =>@template.id}), format: "json"
          @template.reload
          @template.template_data[:field_data].should eql field_ids
          @template.template_data[:custom_data][:items].should eql item_ids
        end

        it "destroy" do
          template_id = @template.id
          put :destroy, params: { id: template_id }, format: "json"
          template = @account.onboarding_templates.find_by(id: template_id)
          template.should be_nil
        end

        it "should retrieve items configured in the kits" do
            tmp_name = Faker::Name.name
            ob_template_params =  onboarding_template_params({:name => tmp_name})
            post :create, params: ob_template_params, format: "json"
            expect(response).to be_successful
            template = @account.onboarding_templates.find_by(name: tmp_name)
            template.should_not be_nil
        end

        it 'should test index when ESM is enabled' do
          ws = @account.workspaces.first
          allow_any_instance_of(Admin::OnboardingTemplatesController).to receive(:esm_allowed?).and_return(true)
          get :index, params: { workspace_id: ws.display_id }, format: 'json'
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body).key?('ws_groups')).to eq(true)
        end

      end

      context "NEGATIVE CASES" do

        it "create" do
          tmp_name = @parent_template.name
          ob_template_params =  onboarding_template_params({:name => tmp_name})
          post :create, params: ob_template_params, format: "json"
          response.body.should =~ /already been taken/
        end

        it "update" do
          tmp_name = @parent_template.name
          @template = create_onboarding_template
          ob_template_params =  onboarding_template_params({:name => tmp_name}).merge({:id =>@template.id })
          post :update, params: ob_template_params, format: :json
          response.body.should =~ /already been taken/
        end

      end

    end

    describe "PARENT TEMPLATE" do

      context "POSITIVE CASES" do

        it "edit" do
          get :edit, format: "json", params: { id: @parent_template.id }
          expect(response).to be_successful_with_body(/#{@parent_template.name}/)
        end

        it "update" do
          field_ids = [@account.reload.employee_onboarding_form.form_data[:fields].keys.sample.dup].compact
          item_ids = get_fresh_item_ids
          put :update, params: onboarding_template_params({field_ids: field_ids, item_ids: item_ids}, true).merge({id: @parent_template.id}), format: "json"
          @parent_template.reload
          @parent_template.template_data[:field_data].should eql field_ids
          @parent_template.template_data[:custom_data][:items].should eql item_ids
        end

      end

      context "NEGATIVE CASES" do

        it "Avoid parent destroy" do
          id = @parent_template.id
          put :destroy, params: { id: id }, :format => "json"
          template = @account.onboarding_templates.find_by(id: id)
          template.should_not be_nil
        end

      end

    end

    describe "VALIDATION CASES" do

        context "should exclude used catalog items" do

          it "new" do
            get :new, :format => "json"
            expect(response).to be_successful
            data_json = JSON.parse(response.body)
            config_items = data_json["form_config"]["items"].values.flatten.inject([]) {|arr, tmp_hash| arr << tmp_hash["id"]  }.flatten.uniq.map(&:to_s)
            exp_items = config_items & get_used_item_ids
            exp_items.should be_empty
          end

          it "edit" do
            template = create_onboarding_template
            get :edit, format: "json", params: { id: template.id }
            expect(response).to be_successful
            data_json = JSON.parse(response.body)
            config_items = data_json["form_config"]["items"].values.flatten.inject([]) {|arr, tmp_hash| arr << tmp_hash["id"]  }.flatten.uniq.map(&:to_s)
            exp_items = config_items & get_used_item_ids
            exp_items.should be_empty
          end

        end

        context "validate catalog items" do

          it "create" do
            used_ids = get_used_item_ids
            tmp_name = Faker::Name.name
            ob_template_params =  onboarding_template_params({:name => tmp_name, :item_ids => used_ids})
            post :create, params: ob_template_params, format: "json"
            expect(response).to be_successful
            template = @account.onboarding_templates.find_by(name: tmp_name)
            template.should_not be_nil
            template.template_data[:custom_data][:items].should_not eql used_ids
          end

          it "update" do
            template = create_onboarding_template
            used_ids = get_used_item_ids
            put :update, params: onboarding_template_params({:item_ids => used_ids}).merge({:id =>template.id}), format: "json"
            template.reload
            template.template_data[:custom_data][:items].should_not eql used_ids
          end

        end

    end

    context "Ticket status update ERM cases " do

      before_all do
        @template1 = create_onboarding_template({ name: 'Child Template1' })
      end

      it "status new" do
        get :new, format: "json"
        expect(response).to be_successful_with_body(/#{@template1.template_data[['status']]}/)
        expect(response).to be_successful
      end

      it "status edit" do
        get :edit, format: "json", params: { id: @template1.id }
        expect(response).to be_successful_with_body(/#{@template1.template_data[['status']]}/)
      end

      it "status create case" do
        tmp_name = Faker::Name.name
        ob_template_params = onboarding_template_params({ name: tmp_name })
        post :create, params: ob_template_params, format: 'json'
        expect(response).to be_successful
        template = @account.onboarding_templates.find_by(name: tmp_name)
        template.template_data['status'].should eql 2
        template.should_not be_nil
      end

      it "status update case" do
        field_ids = [@account.reload.employee_onboarding_form.form_data[:fields].keys.sample.dup].compact
        item_ids = get_fresh_item_ids
        onboarding_params = onboarding_template_params({ field_ids: field_ids, item_ids: item_ids })
        onboarding_params[:employee_onboarding_template][:template_data]['status'] = 3
        put :update, params: onboarding_params.merge({ id: @template1.id }), format: 'json'
        @template1.reload
        @template1.template_data['status'].should eql 3
      end
    end

    describe "CRUD OPERATIONS After sequential ticketing feature" do

      before_all do
        @template_one = create_onboarding_template({ name: 'Child Template 1' })
        @template_two = create_onboarding_template({ name: 'Child Template 2' })
        @template_two.parent_template_id = @template_one.id
        @template_two.save!
        @template_two.reload
      end

      context "POSITIVE CASES" do

        it "sequential ticketing index" do
          get :index, format: 'json'
          expect(response).to be_successful_with_body(/Child Template/)
          json_response = parse_json(response)
          json_response['ticket_heirarchy'].should_not be_nil
        end

        it "sequential ticketing new" do
          get :new, format: 'json'
          expect(response).to be_successful_with_body(/#{@template_two.parent_template_id}/)
          expect(response).to be_successful
          json_response = parse_json(response)
          json_response['predecessor_tickets'].should_not be_nil
        end

        it "sequential ticketing edit" do
          get :edit, format: 'json', params: { id: @template_two.id }
          expect(response).to be_successful_with_body(/#{@template_two.parent_template_id}/)
          json_response = parse_json(response)
          json_response['predecessor_tickets'].should_not be_nil
        end

        it "sequential ticketing create" do
          tmp_name = Faker::Name.name
          ob_template_params = onboarding_template_params({name: tmp_name, parent_template_id: @template_two.id})
          post :create, params: ob_template_params, format: 'json'
          expect(response).to be_successful
          template = @account.onboarding_templates.find_by(name: tmp_name)
          template.should_not be_nil
          json_response = parse_json(response)
          json_response['ticket_heirarchy'].should_not be_nil
        end

        it "sequential ticketing update" do
          field_ids = [@account.reload.employee_onboarding_form.form_data[:fields].keys.sample.dup].compact
          item_ids = get_fresh_item_ids
          template = create_onboarding_template({ name: 'Child Template3' })
          put :update, params: onboarding_template_params({field_ids: field_ids, item_ids: item_ids, parent_template_id: @template_one.id}).merge({id: template.id }), format: 'json'
          template.reload
          template.parent_template_id.should_not be_nil
          json_response = parse_json(response)
          json_response['ticket_heirarchy'].should_not be_nil
        end

        it "sequential ticketing destroy" do
          template_id = @template_one.id
          put :destroy, params: { id: template_id }, format: 'json'
          template = @account.onboarding_templates.find_by(id: template_id)
          template.should be_nil
          @template_two.reload
          @template_two.parent_template_id.should be_nil
        end
      end

      context "NEGATIVE CASES" do

        it "sequential ticketing create" do
          temporary_template = create_onboarding_template({ name: 'template temporary 1' })
          tmp_name = temporary_template.name
          ob_template_params = onboarding_template_params({name: tmp_name})
          post :create, params: ob_template_params, format: 'json'
          response.body.should =~ /already been taken/
        end

        it "sequential ticketing update" do
          temporary_template = create_onboarding_template({ name: 'template temporary 2' })
          tmp_name = temporary_template.name
          @template = create_onboarding_template
          ob_template_params =  onboarding_template_params({name: tmp_name}).merge({id: @template.id, format: 'json'})
          post :update, params: ob_template_params
          response.body.should =~ /already been taken/
        end
      end

      context 'Ticket status update case' do
        it 'Update successor tickets if status is changed to resolved EOB' do
          ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
          ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
          ticket.save!
          successor_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::PENDING })
          successor_ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
          successor_ticket.save!
          TicketMappings.create(predecessor_ticket_id: ticket.id, successor_ticket_id: successor_ticket.id, account_id: @account.id)
          Sidekiq::Testing.inline! do
            ticket.reload
            ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
            ticket.save!
          end
          successor_ticket.reload
          successor_ticket.status.should eql ::Ticket::TicketField::TicketStatus::OPEN
        end
      end
    end
end
