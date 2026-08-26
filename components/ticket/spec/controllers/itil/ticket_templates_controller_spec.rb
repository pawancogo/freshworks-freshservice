# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::TicketTemplatesController do
  include TicketHelper
  include TicketTemplateHelper
  include AttachmentHelper
  include GroupHelper
  include MobileHelper
  include WorkspacesHelper
  include Ticket::TicketFieldsTestHelper

  setup :activate_authlogic

  context 'when account mode is ITSM' do
    before_all do
      @account.ticket_templates.each(&:destroy)
    end

    before do
      @account.reload
      @agent.reload
      create_sample_tkt_templates
      stub_attachment_virus_check
      login_admin
      @account.features.form_templates.create
    end

    describe 'ticket templates - mode specific handling in global workspace' do
      before do
        allow(Workspace).to receive(:current).and_return(Workspace.global_workspace)
      end

      context 'when account mode is itsm' do
        it 'should not render new ticket template form' do
          get :new
          expect(response).to be_redirect
        end

        it 'should not allow access to the ticket templates list page in global workspace' do
          get :index
          expect(response).to be_redirect
        end
      end

      context 'when account mode is msp', account_mode: :msp do
        it 'should render new ticket template form' do
          get :new
          response.body.should include('New Ticket Template')
          expect(response).to be_successful
        end

        it 'should allow access to the ticket templates list page in global and local workspace' do
          get :index
          expect(response).to be_successful
        end
      end
    end

    describe 'GET index' do
      it 'should display the tickets template index page' do
        get :index
        response.should render_template 'itil/ticket_templates/index'
      end

      context 'when workspace ID is global workspace' do
        it 'redirects to dashboard' do
          get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:redirect)
        end
      end
    end

    describe '#new' do
      it 'should render new ticket template form' do
        get :new
        expect(response.body).to include('New Ticket Template')
        expect(response).to be_successful
      end
    end

    describe '#accessible_templates' do
      let!(:ticket_template) { create_tkt_template({ name: 'Tkt Template - New Form', account_id: @account.id, accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] } }) }

      it 'New Ticket Form - select template' do
        get :accessible_templates, format: :json
        expect(response).to be_successful_with_body(/Tkt Template - New Form/)
      end

      it 'should return response for #accessible_templates' do
        ticket_template = create_tkt_template({name: Faker::Lorem.words(number: 3).join, account_id: @account.id,
                                               accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
        get :accessible_templates, format: :json
        expect(response).to be_successful
        json_response['all_acc_templates'].detect { |template| template['name'] == ticket_template.name }.should_not be_nil
      end

      it 'should_not return response for #accessible_templates' do
        @account.ticket_templates.reload.destroy_all
        get :accessible_templates, format: :json
        json_response['all_acc_templates'].should be_empty
      end

      it 'should return response for #accessible_templates esm enabled' do
        create_tkt_template({name: Faker::Lorem.words(number: 3).join, account_id: @account.id,
                             accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
        allow_any_instance_of(Itil::TicketTemplatesController).to receive(:visible_records).and_return(Account.current.ticket_templates.to_a.uniq)
        get :accessible_templates, format: :json
        expect(response).to be_successful
      end
    end

    describe '#create' do
      it 'should create a new template' do
        id = @account.id
        template_name = 'Testing Ticket Template'
        post :create, params: {itil_form_template: { name: template_name, description: Faker::Lorem.sentence(word_count: 2),
                                                     accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                               template_data: {custom_field: {"serial_number_#{id}": '123', "branch_#{id}": Faker::Lorem.sentence(word_count: 1),
                                                              "additional_info_#{id}": Faker::Lorem.paragraph,
                                                              "date_#{id}": '28 Mar, 2016', "average_#{id}": '34.56',
                                                              "availability_#{id}": '1' },
                                               subject: 'sub from template', status: '2', ticket_type: 'Lead', group_id: '4',
                                               responder_id: '735', priority: '1', tags: 'jeju',
                                               ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                               attachments: [{resource: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')},
                                                             {resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                               }
        }
        flash[:notice].should =~ /The template has been created./
        template = @account.ticket_templates.find_by(name: template_name)
        template.should_not be_nil
        template[:template_data][:subject].should eql 'sub from template'
        template[:template_data][:"average_#{id}"].should eql '34.56'
        template.accessible.should_not be_nil
        template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
        template.attachments.first.attachable_type.should be_eql('Itil::FormTemplate')
        template.attachments.size.should be_eql(2)
      end

      it 'should create a new template with multiple groups' do
        templ_name = Faker::Lorem.words(number: 3).join
        post :create, params: {itil_form_template: {name: templ_name, description: Faker::Lorem.sentence(word_count: 2),
                                                    accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups], group_ids: [@groups[0].id, @groups[1].id]}},
                               template_data: {custom_field: {},
                                               subject: 'payment not received', status: '2', ticket_type: '', group_id: '',
                                               responder_id: '', priority: '1', tags: '',
                                               ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                               attachments: [{resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                               }
        }
        flash[:notice].should =~ /The template has been created./
        template = @account.reload.ticket_templates.find_by(name: templ_name)
        template.should_not be_nil
        template[:template_data][:subject].should eql 'payment not received'
        template[:template_data][:status].should eql '2'
        template.accessible.should_not be_nil
        template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
        template.accessible.groups.map(&:id).sort == [@groups[0].id, @groups[1].id].sort
        template.attachments.first.attachable_type.should be_eql('Itil::FormTemplate')
        template.attachments.size.should be_eql(1)
      end

      # template access_type ALL_AGENTS AND GROUPS comes under SHARED VIEW
      # template access_type ONLY ME comes under PERSONAL VIEW
      # name duplications will be validated among the templates in the SHARED view.
      it 'should not create a new template with existing name in same view' do
        new_template = create_tkt_template({ name: 'New ticket template for testing', account_id: @account.id,
                                             accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
        post :create, params: { itil_form_template: { name: new_template.name, description: Faker::Lorem.sentence(word_count: 2),
                                                      accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                                template_data: {custom_field: {},
                                                subject: 'issue in the order', status: '2', ticket_type: '', group_id: '4',
                                                responder_id: '', priority: '1', tags: '',
                                                ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                                attachments: []
                                }
        }
        response.body.should =~ /Duplicate template. Title already exists/
      end
    end

    describe '#edit' do
      it 'should render the template edit page' do
        get :edit, params: { id: @all_agents_template.id }
        expect(response.body).to match(/Template - All agents/)
        expect(response.body).to include('Edit Ticket Template')
        expect(response).to be_successful
      end
    end

    describe '#update' do
      it 'should update the template(all_agents to groups)' do
        id = @account.id
        expect(@all_agents_template.name).to match(/Template - All agents/)
        @all_agents_template.attachments.size.should be_eql(0)
        @all_agents_template[:template_data][:"average_#{id}"].should be_nil
        @all_agents_template[:template_data][:"serial_number_#{id}"].should be_nil
        @all_agents_template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
        template_name = 'Template - All agents updated as groups'
        put :update, params: {itil_form_template: {name: template_name, description: @all_agents_template.name,
                                                   accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                           group_ids: [@groups[2].id, @groups[1].id], id: @all_agents_template.accessible.id}},
                              template_data: {custom_field: {"serial_number_#{id}": '201', "branch_#{id}": Faker::Lorem.sentence(word_count: 1),
                                                             "additional_info_#{id}": Faker::Lorem.paragraph,
                                                             "date_#{id}": '28 Apr, 2015', "average_#{id}": '378.56',
                                                             "availability_#{id}": '1' },
                                              subject: @all_agents_template.template_data[:subject], status: @all_agents_template.template_data[:status],
                                              ticket_type: 'Question', group_id: '4',
                                              responder_id: '735', priority: '1', tags: 'new_tkt',
                                              ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                              attachments: [{resource: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')}]
                              },
                              id: @all_agents_template.id }
        flash[:notice].should =~ /The template has been updated./
        template = @account.ticket_templates.find_by(id: @all_agents_template.id)
        template.should_not be_nil
        template.name.should eql template_name
        template[:template_data][:"serial_number_#{id}"].should eql '201'
        template[:template_data][:"average_#{id}"].should eql '378.56'
        template.accessible.should_not be_nil
        template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
        template.accessible.groups.map(&:id).sort == [@groups[1].id, @groups[2].id].sort
        template.attachments.first.attachable_type.should be_eql('Itil::FormTemplate')
        template.attachments.size.should be_eql(1)
      end

      it 'should not update template with existing name in same view' do
        id = @account.id
        @all_agents_template.reload
        expect(@all_agents_template.name).to match(/Template - All agents/)
        @all_agents_template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
        new_template = create_tkt_template({ name: 'New ticket template for testing 2', account_id: @account.id,
                                             accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
        template_name = new_template.name
        put :update, params: {itil_form_template: {name: template_name, description: @all_agents_template.name,
                                                   accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                                                                           group_ids: [@groups[2].id, @groups[1].id]}},
                              template_data: {custom_field: {"serial_number_#{id}": '52', "branch_#{id}": Faker::Lorem.sentence(word_count: 1),
                                                             "additional_info_#{id}": Faker::Lorem.paragraph,
                                                             "date_#{id}": '28 Apr, 2015', "average_#{id}": '100',
                                                             "availability_#{id}": '1' },
                                              subject: @all_agents_template.template_data[:subject], status: @all_agents_template.template_data[:status],
                                              ticket_type: 'Question', group_id: '4',
                                              responder_id: '735', priority: '1', tags: 'new_tkt',
                                              ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                              attachments: [{resource: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')}]
                              },
                              id: @all_agents_template.id }
        response.body.should =~ /Duplicate template. Title already exists/
        template = @account.ticket_templates.find_by(id: @all_agents_template.id)
        template.should_not be_nil
        template.name.should_not eql template_name
        template[:template_data][:"serial_number_#{id}"].should_not eql '52'
        template[:template_data][:"average_#{id}"].should_not eql '100'
        template.accessible.should_not be_nil
        template.accessible.access_type.should_not eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
      end
    end

    describe '#clone_template' do
      it 'should clone a template' do
        @all_agents_template.reload
        get :clone_template, params: { id: @all_agents_template.id }
        response.should render_template 'itil/ticket_templates/clone_template'
        response.body.should =~ /Copy of #{@all_agents_template.name}/
      end
    end

    describe '#destroy' do
      it 'should delete a template' do
        id = "#{@all_agents_template.id}"
        delete :destroy, params: { id: id }
        @account.ticket_templates.find_by(id: id).should be_nil
      end
    end

    # Search template api equire Elastic Search.
    # there are many issues in consistency between data in ES and SQL.
    #  So not writing test cases judt to check if response is successful
    it 'should return response for #search_templates' do
      ticket_template = nil
      Sidekiq::Testing.inline! do
        ticket_template = create_tkt_template({name: Faker::Lorem.words(number: 3).join, account_id: @account.id,
                                               accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
      end
      @account.ticket_templates.reload
      get :search_templates, params: { search_string: ticket_template.name.split(' ')[0] }, format: :json
      expect(response).to be_successful
    end

    it 'should_not return response for #search_templates' do
      get :search_templates, params: { search_string: Faker::Lorem.words(number: 3).join }, format: :json
      json_response['all_acc_templates'].should be_empty
    end

    it 'should return response for facilities template esm enabled' do
      workspace = @account.workspaces.create({ name: 'Facilities', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: false })
      workspace.make_current
      @controller.safe_send(:initialize_variable)
      expect(response).to be_successful
      workspace.destroy
    end

    it 'should return response for hr template esm enabled' do
      workspace = @account.workspaces.create({ name: 'HR', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: false })
      workspace.make_current
      @controller.safe_send(:initialize_variable)
      expect(response).to be_successful
      workspace.destroy
    end

    it 'should return response for legal template esm enabled' do
      workspace = @account.workspaces.create({ name: 'Legal', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal], primary: false })
      workspace.make_current
      @controller.safe_send(:initialize_variable)
      expect(response).to be_successful
      workspace.destroy
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    before do
      @account.features.form_templates.create
      login_admin
      @account.global_workspace_from_cache.make_current
    end

    describe '#POST create' do
      let(:agent_group) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      context 'when workspace is global' do
        it 'creates a ticket template with global workspace' do
          post :create, params: {itil_form_template: { name: 'Global Workspace Template', description: Faker::Lorem.sentence(word_count: 2),
                                                       accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                                 template_data: {subject: 'Global Template Subject', status: '2', ticket_type: TicketConstants::INCIDENT, group_id: agent_group.id,
                                                 responder_id: @agent.id, priority: '1', tags: 'global',
                                                 ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                                 attachments: [{resource: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')}] },
                                 workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          }
          flash[:notice].should =~ /The template has been created./
          template = @account.ticket_templates.last
          expect(template.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end
    end

    describe '#PUT update' do
      context 'when workspace is global' do
        let(:global_template) do
          create_tkt_template({ name: 'Global Workspace Template', account_id: @account.id,
                                                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                                      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        end

        it 'updates the global workspace template' do
          put :update, params: {itil_form_template: {name: 'Updated Global Template', description: 'Updated Description',
                                                     accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                                template_data: {subject: 'Updated Subject', status: '2', ticket_type: TicketConstants::INCIDENT, group_id: '',
                                                responder_id: '', priority: '1', tags: '',
                                                ticket_body_attributes: {description_html: Faker::Lorem.paragraph},
                                                attachments: []},
                                id: global_template.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          flash[:notice].should =~ /The template has been updated./
          updated_template = @account.ticket_templates.find(global_template.id)
          expect(updated_template.name).to eq('Updated Global Template')
          expect(updated_template.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end
    end

    describe '#DELETE destroy' do
      context 'when workspace is global' do
        let(:global_template) do
          create_tkt_template({ name: 'Global Workspace Template', account_id: @account.id,
                                                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                                      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        end

        it 'deletes the global workspace template' do
          delete :destroy, params: { id: global_template.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(@account.ticket_templates.find_by(id: global_template.id)).to be_nil
        end
      end
    end

    describe '#GET index' do
      let(:global_ticket_template) do
        create_tkt_template({ name: 'Global Workspace Template', account_id: @account.id,
                                                          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                                          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end
      let(:new_ws) { create_workspace }
      let(:client_specific_ticket_template) do
        create_tkt_template({ name: 'Client Specific Template', account_id: @account.id,
                                                                  accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] },
                                                                  workspace_id: new_ws.display_id })
      end

      context 'when workspace is global' do
        before do
          global_ticket_template
          client_specific_ticket_template
        end

        it 'lists only global templates' do
          get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to be_successful
          expect(assigns(:all_items)).to include(global_ticket_template)
          expect(assigns(:all_items)).not_to include(client_specific_ticket_template)
        end
      end

      context 'when workspace is default client' do
        it 'renders 404' do
          get :index, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    describe '#new' do
      context 'when workspace is global' do
        it 'should render new ticket template form for global workspace with department field hidden' do
          get :new, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response.body).to include('New Ticket Template')
          expect(response).to be_successful
          expect(response.body).not_to match(/data-field-section="department_id"/)
        end

        context 'when lookup fields are present' do
          let!(:agent_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents], field_alias: 'agents') }
          let!(:location_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations], field_alias: 'locations') }
          let!(:contacts_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters], field_alias: 'contacts') }
          let!(:all_users_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], field_alias: 'all_users') }
          let!(:department_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], field_alias: 'departments') }
          let!(:agent_multi_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents], field_alias: 'multi_lookup_agents', field_type: 'custom_multi_lookup') }
          let!(:location_multi_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations], field_alias: 'multi_lookup_locations', field_type: 'custom_multi_lookup') }
          let!(:contacts_multi_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters], field_alias: 'multi_lookup_contacts', field_type: 'custom_multi_lookup') }
          let!(:all_users_multi_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], field_alias: 'multi_lookup_all_users', field_type: 'custom_multi_lookup') }
          let!(:department_multi_lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], field_alias: 'multi_lookup_departments', field_type: 'custom_multi_lookup') }

          it 'should render new ticket template form with lookup fields' do
            get :new, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
            expect(response).to be_successful
            expect(response.body).to match(/lf_agents/)
            expect(response.body).not_to match(/lf_locations/)
            expect(response.body).not_to match(/lf_contacts/)
            expect(response.body).not_to match(/lf_all_users/)
            expect(response.body).not_to match(/lf_departments/)
            expect(response.body).to match(/lf_multi_lookup_agents/)
            expect(response.body).not_to match(/lf_multi_lookup_locations/)
            expect(response.body).not_to match(/lf_multi_lookup_contacts/)
            expect(response.body).not_to match(/lf_multi_lookup_all_users/)
            expect(response.body).not_to match(/lf_multi_lookup_departments/)
          end
        end
      end
    end

    describe '#clone_template' do
      context 'when workspace is global' do
        let(:global_template) do
          create_tkt_template({ name: 'Global Workspace Template', account_id: @account.id,
                                                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                                      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        end

        it 'should clone a global template' do
          get :clone_template, params: { id: global_template.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          response.should render_template 'itil/ticket_templates/clone_template'
          response.body.should =~ /Copy of #{global_template.name}/
        end
      end
    end

    describe '#edit' do
      let(:global_ticket_template) do
        create_tkt_template({ name: 'Global Workspace Template', account_id: @account.id,
                                                          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                                          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end

      it 'should render the template edit page' do
        get :edit, params: { id: global_ticket_template.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        expect(response.body).to match(/Global Workspace Template/)
        expect(response).to be_successful
      end
    end
  end
end
