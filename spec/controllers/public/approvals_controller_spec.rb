require 'spec_helper'
# require 'sidekiq/testing'
# require 'authlogic/test_case'
describe Public::ApprovalsController do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include AttachmentHelper
  include MobileHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Itil::ApprovalHelper
  include Itil::ApprovalsMicroserviceHelper
  include Ticket::TicketFieldsSpecHelper

    setup :activate_authlogic
    let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }
    let(:change) { create_change }
    let(:ticket) { create_ticket(ticket_type: 'Service Request') }
    let(:approval) {
        FactoryBot.create(:itil_approvals,
                           user: @agent,
                           member: users.first,
                           approvable_id: ticket.id,
                           approvable_type: "Helpdesk::Ticket",
                           approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                           approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    }

    before(:each) do
        stub_attachment_virus_check
    end

    describe '#update' do
        it 'should update approval and add remark without html scripts' do
            input_remark = '>]<img src=x onerror=alert(document.domain)>'
            sanitized_remark = '>]'
            token = approval.generate_jwt_token
            session[:original_user] = @agent.id
            put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: input_remark}, value: token, id: 'token' }, format: 'js'
            response.should be_successful
            approval.reload
            expect(approval.remark.last[1]).to eq(sanitized_remark)
          end

        it "should render update when format is js" do
            token = approval.generate_jwt_token
            payload = Itil::Approval.decode_jwt_token(token)
            put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            response.should render_template "public/approvals/_update"
        end
        it "should render update when force_authn_for_public_url is enabled for account " do
          allow_any_instance_of(Account).to receive(:force_authn_for_public_url?).and_return(true)
          allow_any_instance_of(User).to receive(:check_force_authn_redis_key).and_return("#{Itil::Approval::APPROVALS_PATH_BY_CLASS[ticket.class.name]}#{ticket.display_id}")
          token = approval.generate_jwt_token
          Itil::Approval.decode_jwt_token(token)
          put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'js'
          expect(response).to be_successful
          response.should render_template "public/approvals/_update"
        end
        it "should render update when purchase order format is js" do
            vendor = Itil::Vendor.first
            login_admin
            @account.purchase_order_form.delete if !@account.purchase_order_form.nil?
            # Seeding new form by enabling feature for current account
            @account.remove_features(["purchase_order"])
            @account.add_features(["purchase_order"])
            po = Pom::PurchaseOrder.create(name: "po_name", po_number: "PO-1234", vendor_id: vendor.id, vendor_details: "vendor details", shipping_address: "abc", billing_same_as_shipping: true, "currency_code": "USD",
                "conversion_rate": 1.0)
            po_approval = FactoryBot.create(:itil_approvals,
                                             user: @agent,
                                             member: users.first,
                                             approvable_id: po.id,
                                             approvable_type: "Pom::PurchaseOrder",
                                             approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                             approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = po_approval.generate_jwt_token
            payload = Itil::Approval.decode_jwt_token(token)
            put :update, params: { itil_approval: {approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            Pom::PurchaseOrder.destroy_all
        end
        it "when format is nmobile" do
            token = approval.generate_jwt_token
            payload = Itil::Approval.decode_jwt_token(token)
            put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'nmobile'
            json_response["success"].should be_truthy
            expect(response).to be_successful
        end
        it "when item is not saved and format is nmobile" do
            token = approval.generate_jwt_token
            payload = Itil::Approval.decode_jwt_token(token)
            allow_any_instance_of(Itil::Approval).to receive(:save).and_return(false)
            allow_any_instance_of(Itil::Approval).to receive(:errors).and_return(ActiveModel::Errors.new(Itil::Approval.new).tap { |e| e.add(:error, 'Invalid Record') })
            put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'nmobile'
            json_response["success"].should be_falsey
            response.body.should =~ /errors/
        end

        it 'should update approval with delegatee information' do
            approval.delegatee_id = @agent.id
            approval.save
            token = approval.generate_jwt_token(approval.delegatee_id)
            put :update, params: { itil_approval: { approval_status: approval.approval_status, remark: Faker::Lorem.paragraph }, value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            response.should render_template 'public/approvals/_update'
        end
    end
    describe '#show' do
        it "should redirect to ticket page" do
            token = approval.generate_jwt_token
            allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            response.should be_redirect
            text = "helpdesk/tickets"
            response.body.should =~ /#{text}/
        end
        it "should redirect to change page" do
            approval = FactoryBot.create(:itil_approvals,
                    user: @agent,
                    member: users.first,
                    approvable_id: change.id,
                    approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                    approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = approval.generate_jwt_token
            allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: true }, format: 'js'
            response.should be_redirect
            text = "itil/changes"
            response.body.should =~ /#{text}/

        end
        it "should redirect to purchase order page" do
            vendor = Itil::Vendor.first
            login_admin
            @account.purchase_order_form.delete if !@account.purchase_order_form.nil?
            # Seeding new form by enabling feature for current account
            @account.remove_features(["purchase_order"])
            @account.add_features(["purchase_order"])
            po = Pom::PurchaseOrder.create(name: "po_name", po_number: "PO-1", vendor_id: vendor.id, vendor_details: "vendor details", shipping_address: "abc", billing_same_as_shipping: true, "currency_code": "USD",
                                                     "conversion_rate": 1.0)
            po_approval = FactoryBot.create(:itil_approvals,
                                             user: @agent,
                                             member: users.first,
                                             approvable_id: po.id,
                                             approvable_type: "Pom::PurchaseOrder",
                                             approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                             approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = po_approval.generate_jwt_token
            allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            response.should be_redirect
            Pom::PurchaseOrder.destroy_all
        end
        it "when format is html" do
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: 'html'
            expect(response).to be_successful
            response.body.should =~ /Confirm Approval/
        end

        it 'should render new approval enhancement page' do
          sr_ticket = create_ticket(ticket_type: 'Service Request')
          tkt_approval = FactoryBot.create(:itil_approvals,
                                            user: @agent,
                                            member: users.first,
                                            approvable_id: sr_ticket.id,
                                            approvable_type: 'Helpdesk::Ticket',
                                            approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                            approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          token = tkt_approval.generate_jwt_token
          put :show, params: { value: token, id: 'token' }, format: :html
          expect(response).to be_successful
          expect(response.body).to match(/class=\"btn remark_toggle\"/)
        end

        it 'should render new approval enhancement page with no approve/reject icon when user is assumed' do
            sr_ticket = create_ticket(ticket_type: 'Service Request')
            session[:original_user] = @agent.id
            session[:assumed_user] = users.first.id
            tkt_approval = FactoryBot.create(:itil_approvals,
                                              user: @agent,
                                              member: users.first,
                                              approvable_id: sr_ticket.id,
                                              approvable_type: 'Helpdesk::Ticket',
                                              approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                              approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = tkt_approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: :html
            expect(response).to be_successful
            expect(response.body).not_to match(/class=\"btn remark_toggle\"/)
        ensure
            session.delete(:original_user)
            session.delete(:assumed_user)
        end

        it "should render json when format is nmobile" do
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: 'nmobile'
            response.body.should =~ /approval/
            expect(response).to be_successful
        end

        it 'should render error when token is invalid' do
            put :show, params: { value: 'test_token', id: 'token' }, format: 'nmobile'
            expect(response.code&.to_i).to eq(404)
        end

        it "should render json when format is nmobile and current_user" do
            token = approval.generate_jwt_token
            allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'nmobile'
            response.body.should =~ /approvable_type/
            expect(response).to be_successful
        end

        it "should render json when format is js, render_item_show is false and approvable_type is purchase_order" do
            vendor = Itil::Vendor.first
            login_admin
            @account.purchase_order_form.delete if !@account.purchase_order_form.nil?
            # Seeding new form by enabling feature for current account
            @account.remove_features(["purchase_order"])
            @account.add_features(["purchase_order"])
            po = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details', shipping_address: 'abc', billing_same_as_shipping: true, 'currency_code': 'USD',
                                                     'conversion_rate': 1.0)
            approval = create_approval(approvable: po, approvable_type: "Pom::PurchaseOrder")
            approval.remark = nil
            approval.save!
            token = approval.generate_jwt_token
            allow(@controller).to receive(:privilege?).and_return(false)
            allow_any_instance_of(Pom::PurchaseOrder).to receive(:active_fields).and_return([])
            put :show, params: { value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            response.should render_template 'public/approvals/show'
        end

        it "should render json when format is js, render_item_show is true and approvable_type is purchase_order" do
          vendor = Itil::Vendor.first
          login_admin
          @account.purchase_order_form.delete if !@account.purchase_order_form.nil?
          # Seeding new form by enabling feature for current account
          @account.remove_features(["purchase_order"])
          @account.add_features(["purchase_order"])
          po = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details', shipping_address: 'abc', billing_same_as_shipping: true, 'currency_code': 'USD',
                                         'conversion_rate': 1.0)
          approval = create_approval(approvable: po, approvable_type: "Pom::PurchaseOrder")
          approval.remark = nil
          approval.save!
          token = approval.generate_jwt_token
          allow_any_instance_of(Pom::PurchaseOrder).to receive(:active_fields).and_return([])
          put :show, params: { value: token, id: 'token' }, format: 'js'
          expect(response).to have_http_status(:found)
          expect(response.headers["Content-Type"]).to include("text/javascript")
          expected_url = "#{@account.host}/a/purchase_orders/#{po.display_id}"
          expect(response.body).to match(%r{<a href=["']https?://#{Regexp.escape(expected_url)}["']>redirected</a>})
        end

        it "when format is html and parent is ApprovalModuleMapping" do
            log_in(@agent)
            member_agent = add_test_agent(@account)
            restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
            rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
            allow(@controller).to receive(:render_item_show?).and_return(true)
            approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            response.should render_template 'public/approvals/show'
        end

        it "should render json when format is nmobile and do_not_redirect_to_approvable is true" do
            token = approval.generate_jwt_token
            allow(@controller).to receive(:is_native_mobile?).and_return(true)
            allow(@controller).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
            expect(JSON.parse(response.body).keys).to include("approval")
            expect(JSON.parse(response.body)["approval"]).to_not eq(nil)
            expect(response).to be_successful
        end

        context 'attachment key renaming in mobile approval response' do
          before(:each) do
            allow(@controller).to receive(:is_native_mobile?).and_return(true)
            allow(@controller).to receive(:render_item_show?).and_return(true)
          end

          it 'should rename add_attachments key to attachments when present' do
            token = approval.generate_jwt_token
            mock_approval_json = {
              'approval' => {
                'id' => approval.id,
                'approvable' => {
                  'display_id' => ticket.display_id,
                  'collect_attachments' => [
                    { 'id' => 1, 'content_file_name' => 'file.pdf' }
                  ]
                }
              }
            }

            allow_any_instance_of(Itil::Approval).to receive(:to_mob_public_approval_json).and_return(mock_approval_json)

            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'

            response_body = JSON.parse(response.body)

            # Verify add_attachments key is renamed to attachments
            expect(response_body['approval']['approvable']).to have_key('attachments')
            expect(response_body['approval']['approvable']).to_not have_key('add_attachments')
            expect(response_body['approval']['approvable']['attachments']).to be_an(Array)
            expect(response_body['approval']['approvable']['attachments'].first['content_file_name']).to eq('file.pdf')
            expect(response).to be_successful
          end

          it 'should handle missing add_attachments key gracefully' do
            token = approval.generate_jwt_token
            mock_approval_json = {
              'approval' => {
                'id' => approval.id,
                'approvable' => {
                  'display_id' => ticket.display_id
                }
              }
            }

            allow_any_instance_of(Itil::Approval).to receive(:to_mob_public_approval_json).and_return(mock_approval_json)

            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'

            response_body = JSON.parse(response.body)

            # Verify no attachments key is added when add_attachments is missing
            expect(response_body['approval']['approvable']).to_not have_key('add_attachments')
            expect(response).to be_successful
          end

          it 'should rename add_attachments to attachments even when empty' do
            token = approval.generate_jwt_token
            mock_approval_json = {
              'approval' => {
                'id' => approval.id,
                'approvable' => {
                  'display_id' => ticket.display_id,
                  'collect_attachments' => []
                }
              }
            }

            allow_any_instance_of(Itil::Approval).to receive(:to_mob_public_approval_json).and_return(mock_approval_json)

            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'

            response_body = JSON.parse(response.body)

            # Verify add_attachments key is renamed even when empty
            expect(response_body['approval']['approvable']).to have_key('attachments')
            expect(response_body['approval']['approvable']).to_not have_key('add_attachments')
            expect(response_body['approval']['approvable']['attachments']).to eq([])
            expect(response).to be_successful
          end
        end

        context 'should render approver visible fields' do
          before(:each) do
            @field_options = {}
            @field_options[:meta] = {}
            @field_options[:meta][:visible_in_approvals_page] = true
            allow(@controller).to receive(:is_native_mobile?).and_return(true)
            allow(@controller).to receive(:render_item_show?).and_return(true)
            @account.clear_ticket_fields_from_cache
            @account.clear_change_fields_from_cache
          end

          it 'when format is nmobile and do_not_redirect_to_approvable is true for ticket' do
            field = @account.ticket_fields.find_by(field_type: :default_requester)
            field.update(field_options: @field_options)
            create_custom_field_ticket("custom_text", :text)
            field = @account.ticket_fields.find_by(field_type: :custom_text)
            field.update(field_options: @field_options)
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
            expect(JSON.parse(response.body).keys).to include('approval')
            expect(JSON.parse(response.body)['approval']).to_not eq(nil)
            expect( JSON.parse(response.body)['approval']['approvable']).to_not eq(nil)
            expect( JSON.parse(response.body)['approval']['approvable']['service_requested_items']).to_not eq(nil)
            expect(response).to be_successful
          end

          it "should return public approval details with ticket content field" do
            @field_options[:content_details] = Faker::Lorem.characters(number: 20)
            create_custom_field_ticket("custom_text", :text)
            field = @account.ticket_fields.find_by(field_type: :custom_text)
            field.update(field_options: @field_options)
            field.update(field_type: 'custom_content')
            token = approval.generate_jwt_token
            allow(@controller).to receive(:render_item_show?).and_return(false)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            expect(response.content_type).to eq('application/json; charset=utf-8')
            response_body = JSON.parse(response.body)
            expect( response_body ).to have_key("approval")
            expect( response_body["approval"] ).not_to be_nil
            expect( response_body['approval']['approvable'] ).to_not eq(nil)
            expect( response_body['approval']['approvable']['service_requested_items'] ).to_not eq(nil)
          end

          it "should return public approval details with ticket nested field" do
            workspace_id = Workspace.primary_workspace.display_id
            create_nested_field_ticket({labels: %w(custom_parent custom_child custom_grandchild)})
            create_ticket_field_mapping(@account.id, { workspace_id: workspace_id })
            clear_ws_ticket_field_cache(Workspace.primary_workspace)
            field = @account.ticket_fields.find_by(field_type: :nested_field)
            field.update(field_options: @field_options)
            token = approval.generate_jwt_token
            allow(@controller).to receive(:render_item_show?).and_return(false)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            expect(response).to be_successful
            expect(response.content_type).to eq('application/json; charset=utf-8')
            response_body = JSON.parse(response.body)
            expect( response_body ).to have_key("approval")
            expect( response_body["approval"] ).not_to be_nil
            expect( response_body['approval']['approvable'] ).to_not eq(nil)
            expect( response_body['approval']['approvable']['service_requested_items'] ).to_not eq(nil)
          end

          it 'when format is nmobile and do_not_redirect_to_approvable is true for change' do
            field = @account.change_fields.find_by(field_type: :default_requester)
            field.write_attribute('field_options', @field_options.to_json)
            field.save
            custom_field = create_change_date_field
            custom_field.write_attribute('field_options', @field_options.to_json)
            custom_field.save
            approval = approval_create(change)
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
            result = JSON.parse(response.body)
            expect(result.keys).to include('approval')
            expect(result['approval']).to_not eq(nil)
            expect( result['approval']['approvable']['default_fields']).to_not eq({})
            expect( result['approval']['approvable']['custom_fields']).to_not eq({})
            expect( result['approval']['approvable']['planning_fields']).to_not eq(nil)
          end

          it 'change public approval page - default field translation' do
            field = @account.change_fields.find_by(field_type: :default_requester)
            field.write_attribute('field_options', @field_options.to_json)
            field.save
            custom_field = create_custom_field('change', { field_type: 'custom_number' })
            custom_field.write_attribute('field_options', @field_options.to_json)
            custom_field.save
            approval = approval_create(change)
            token = approval.generate_jwt_token
            allow_any_instance_of(User).to receive(:language).and_return(:fr)
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
            expect(response.body).to include('Date de début planifiée')
          end

          it 'response should contain nested field value' do
            @account.clear_change_fields_from_cache
            category_field_value = set_category_field_value(change)
            field = @account.change_fields.find_by(field_type: :default_category)
            field.write_attribute('field_options', @field_options.to_json)
            field.save
            approval = approval_create(change)
            allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([field])
            token = approval.generate_jwt_token
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
            expect(response.body).to include(category_field_value[:category])
            expect(response.body).to include(category_field_value[:sub_category])
          end
        end

        it "should rendor json when format is nmobile and do_not_redirect_to_approvable is not sent" do
            token = approval.generate_jwt_token
            allow(@controller).to receive(:is_native_mobile?).and_return(true)
            allow(@controller).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'nmobile'
            expected_response = {'approvable_type' => 'Helpdesk::Ticket', 'aprovable_display_id' => ticket.display_id}
            expect(JSON.parse(response.body)).to eq(expected_response)
        end

        it "should rendor json when format is nmobile and do_not_redirect_to_approvable is false" do
            token = approval.generate_jwt_token
            allow(@controller).to receive(:is_native_mobile?).and_return(true)
            allow(@controller).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'false' }, format: 'nmobile'
            expected_response = {'approvable_type' => 'Helpdesk::Ticket', 'aprovable_display_id' => ticket.display_id}
            expect(JSON.parse(response.body)).to eq(expected_response)
        end

        it "should redirect to ticket detail page when format is js and request is not from mobile" do
            token = approval.generate_jwt_token
            allow(@controller).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            response.should redirect_to "/helpdesk/tickets/#{ticket.display_id}"
        end

        it "should redirect to change detail page when format is js and request is not from mobile" do
            approval = create_approval(approvable: change)
            token = approval.generate_jwt_token
            allow(@controller).to receive(:render_item_show?).and_return(true)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            response.should redirect_to "/itil/changes/#{change.display_id}"
        end

        it "should redirect to public approval page when format is js and render_item_show is false and parent is ticket" do
            token = approval.generate_jwt_token
            allow(@controller).to receive(:render_item_show?).and_return(false)
            put :show, params: { value: token, id: 'token' }, format: 'js'
            expect(response.body).to include('public-approval-enhancement')
            response.should render_template 'public/approvals/_approval_enhancement'
            expect(response).to be_successful
        end

        it "when token is empty and format is html" do
            put :show, params: { id: 'token' }, format: 'html'
            response.body.should =~ /token-expired/
            response.should render_template "public/approvals/_token_expired"
            expect(response).to be_successful
        end

        it "returns a failure message when token is empty and id is empty with format as JSON" do
          put :show, params: { id: '' }, format: :json
          expect(JSON.parse(response.body)).to include(
                                                 "failure" => true,
                                                 "reason" => "The approval request has progressed to the next level of approval"
                                               )
        end

        context 'when token_expired is called with workspace approval' do
          let(:workspace) { create_workspace({}) }
          let(:leader_user) { add_test_agent(@account) }
          let(:approval_mapping) do
            mapping = ApprovalModuleMapping.create(
              actionable: workspace,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
              actionable_data: leader_user.id.to_s
            )
            mapping.reload
            mapping
          end
          let(:workspace_approval) { approval_mapping.approvals.first }
          before do
            WorkspacePrivilege.find_or_create_by(
              workspace_id: workspace.display_id,
              user_id: leader_user.id
            ).update(leader: true)
            approval_mapping
          end

          it 'should show approval has progressed to the next level - html' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            sr_ticket = workspace
            mapping = ApprovalModuleMapping.create(
              actionable: sr_ticket,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
              actionable_data: leader_user.id.to_s
            )
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: mapping.id,
                                                approvable_type: 'ApprovalModuleMapping',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
                                            )
            payload = [tkt_approval.id, tkt_approval.delegatee_id, tkt_approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            controller.instance_variable_set('@is_workspace_approval', true)
            put :show, params: { value: token, id: 'token' }, format: :html
            expect(response).not_to be_nil
          end

          it 'should show approval has progressed to the next level - json' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            sr_ticket = workspace
            mapping = ApprovalModuleMapping.create(
              actionable: sr_ticket,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
              actionable_data: leader_user.id.to_s
            )
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: mapping.id,
                                                approvable_type: 'ApprovalModuleMapping',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
                                            )
            payload = [tkt_approval.id, tkt_approval.delegatee_id, tkt_approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            controller.instance_variable_set('@is_workspace_approval', true)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'should show approval when approval_id is nil' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            sr_ticket = workspace
            mapping = ApprovalModuleMapping.create(
              actionable: sr_ticket,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
              actionable_data: leader_user.id.to_s
            )
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: mapping.id,
                                                approvable_type: 'ApprovalModuleMapping',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
                                            )
            payload = [nil, tkt_approval.delegatee_id, tkt_approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            controller.instance_variable_set('@is_workspace_approval', true)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns false when approval not found' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            payload = [999999, nil, Time.now.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns false when approvable is nil' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            mapping = ApprovalModuleMapping.create(actionable: workspace, actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: leader_user.id.to_s)
            mapping.reload
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: mapping.id, approvable_type: 'ApprovalModuleMapping', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            mapping.destroy
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns true when actionable is a Workspace' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            mapping = ApprovalModuleMapping.create(actionable: workspace, actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: leader_user.id.to_s)
            mapping.reload
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: mapping.id, approvable_type: 'ApprovalModuleMapping', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns true when actionable is a Workspace' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            mapping = ApprovalModuleMapping.create(actionable: workspace, actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: leader_user.id.to_s)
            mapping.reload
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: mapping.id, approvable_type: 'ApprovalModuleMapping', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            workspace.destroy
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns false when actionable is not a Workspace' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            ticket = create_ticket
            mapping = ApprovalModuleMapping.create(actionable: ticket, actionable_method: 1, approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: leader_user.id.to_s)
            mapping.reload
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: mapping.id, approvable_type: 'ApprovalModuleMapping', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns false when decoded_payload is not an Array' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            invalid_token = 'invalid_token_value'
            put :show, params: { value: invalid_token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'workspace_approval_from_token? returns false when approvable_type is not ApprovalModuleMapping' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            ticket = create_ticket
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: ticket.id, approvable_type: 'Helpdesk::Ticket', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'Helpdesk::Ticket']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end

          it 'should return true when workspace approval is cancelled - json' do
            allow_any_instance_of(described_class).to receive(:check_visibility).and_return(false)
            mapping = ApprovalModuleMapping.create(
              actionable: workspace,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled],
              actionable_data: leader_user.id.to_s
            )
            mapping.reload
            approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: mapping.id, approvable_type: 'ApprovalModuleMapping', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
            payload = [approval.id, approval.delegatee_id, approval.updated_at.to_i, 'ApprovalModuleMapping']
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :json
            expect(response).not_to be_nil
          end
        end

        it 'should show approval has progressed to the next level - show action' do
            sr_ticket = create_ticket(ticket_type: 'Service Request')
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: sr_ticket.id,
                                                approvable_type: 'Helpdesk::Ticket',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
                                            )
            payload = [Faker::Number.number(digits: 10), tkt_approval.delegatee_id, tkt_approval.updated_at.to_i]
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :show, params: { value: token, id: 'token' }, format: :html
            expect(response).to be_successful
            response.body.should =~ /Pending Approval/
        end

        it 'should show approval has progressed to the next level when payload is valid - update action' do
            sr_ticket = create_ticket(ticket_type: 'Service Request')
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: sr_ticket.id,
                                                approvable_type: 'Helpdesk::Ticket',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
                                                remark: []
                                            )
            payload = [Faker::Number.number(digits: 10), tkt_approval.delegatee_id, tkt_approval.updated_at.to_i]
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            put :update, params: { itil_approval: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], remark: 'test remark' }, value: token, id: 'token' }, format: 'html'
            expect(response).to be_successful
            response.body.should =~ /Pending Approval/
        end

        it 'should show approval has progressed to the next level when payload is valid and approval is not part of latest level - update action' do
            sr_ticket = create_ticket(ticket_type: 'Service Request')
            tkt_approval = FactoryBot.create(
                                                :itil_approvals,
                                                user: @agent,
                                                member: users.first,
                                                approvable_id: sr_ticket.id,
                                                approvable_type: 'Helpdesk::Ticket',
                                                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
                                                remark: []
                                            )
            payload = [tkt_approval.id, tkt_approval.delegatee_id, tkt_approval.updated_at.to_i]
            token = JWT.encode(payload, Helpdesk::SECRET_2)
            allow_any_instance_of(Helpdesk::Ticket).to receive(:latest_approvals).and_return(Itil::Approval.none)
            put :update, params: { itil_approval: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], remark: 'test remark' }, value: token, id: 'token' }, format: 'html'
            expect(response).to be_successful
            response.body.should =~ /Pending Approval/

        end

        it 'Should redirect to new approval page' do
          begin
            @account.enable_ticket_approval_attachment!
            file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
            tkt_with_attachment = create_ticket({
              status: 2,
              attachments: {
                resource: file,
                description: Faker::Lorem.characters(number: 10)
              }
            })
            tkt_approval = FactoryBot.create(:itil_approvals,
                                              user: @agent,
                                              member: users.first,
                                              approvable_id: tkt_with_attachment.id,
                                              approvable_type: 'Helpdesk::Ticket',
                                              approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                              approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = tkt_approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: 'html'
            expect(response).to be_successful
            response.should render_template 'public/approvals/_approval_enhancement'
          ensure
            @account.clear_ticket_approval_attachment!
          end
        end

        it 'Should redirect to approval page for archival ticket' do
          @account.enable_ticket_approval_attachment!
          allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
          allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(6)
          allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
          Archive::TicketWorker.new.perform(test_tkt.id)
          arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
          tkt_approval = FactoryBot.create(:itil_approvals,
                                           user: @agent,
                                           member: users.first,
                                           approvable_id: arch_ticket.id,
                                           approvable_type: 'Helpdesk::ArchivedDB::Ticket',
                                           approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                           approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          token = tkt_approval.generate_jwt_token
          allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(test_tkt)
          put :show, params: { value: token, id: 'token' }, format: 'html'
          expect(response).to be_successful
          response.should render_template 'public/approvals/_approval_enhancement'
        end

    end
    describe "#bulk_update" do
        let(:approval1) {
        FactoryBot.create(:itil_approvals,
                    user: @agent,
                    member: users.first,
                    approvable_id: ticket.id,
                    approvable_type: "Helpdesk::Ticket",
                    approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                    approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        }
        let(:approval2) {
        FactoryBot.create(:itil_approvals,
                    user: @agent,
                    member: users.first,
                    approvable_id: ticket.id,
                    approvable_type: "Helpdesk::Ticket",
                    approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                    approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        }
        it "should render json" do
            token1 = approval1.generate_jwt_token
            token2 = approval2.generate_jwt_token
            token = [token1,token2]
            put :bulk_update, params: { tokens: token, itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph} }, format: 'nmobile'
            json_response["updated_approvals"].should_not be_empty
            json_response.should include("success")
        end
        it "should add to expired tokens " do
            token1 = approval1.generate_jwt_token
            token = [token1]
            allow_any_instance_of(Public::ApprovalsController).to receive(:load_approval_from_payload).and_return(nil)
            put :bulk_update, params: { tokens: token, itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph} }, format: 'nmobile'
            json_response["expired_tokens"].should_not be_empty
            json_response.should include("success")
        end
        it "should add to failed approvals" do
            token1 = approval1.generate_jwt_token
            token2 = approval2.generate_jwt_token
            token = [token1,token2]
            allow_any_instance_of(Public::ApprovalsController).to receive(:is_member_or_delegatee_deleted).and_return(true)
            put :bulk_update, params: { tokens: token, itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph} }, format: 'nmobile'
            json_response["failed_approval_ids"].should_not be_empty
            json_response.should include("success")
        end
    end
    describe "#index" do
        it "should render result  when type is ticket " do
            get :index, params: { per_page: 10, page: 1, types: %w(tickets itil_changes), type: 'ticket', current_user: users.first }, format: 'nmobile'
            expect(response).to be_successful
            response.body.should =~ /approvals/
        end

        it "should render result with subject, priority when type is ticket " do
            log_in(@agent)
            ticket = create_ticket(ticket_type: 'Service Request')
            create_approval(approvable: ticket, member_id: @agent.id, user: @agent.id, approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            get :index, params: { per_page: 10, page: 1, types: %w[tickets itil_changes], current_user: @agent }, format: "nmobile"
            expect(response).to be_successful
            result = JSON.parse( response.body)
            expect(result["approvable_tickets"][0]["ticket"].keys).to include("priority")
            expect(result["approvable_tickets"][0]["ticket"].keys).to include("subject")
        end

        it "should render result with subject, priority and requester when type is change " do
            log_in(@agent)
            change = create_change
            create_approval(approvable: change, member_id: @agent.id, user: @agent.id, approvable_type: 'Itil::Change',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            get :index, params: { per_page: 10, page: 1, types: %w[tickets itil_changes], current_user: @agent }, format: "nmobile"
            expect(response).to be_successful
            result = JSON.parse( response.body)
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("priority")
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("subject")
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("requester")
        end
        it "should render result when type is change" do
            get :index, params: { per_page: 10, page: 1, types: %w(tickets itil_changes), type: 'itil_changes', current_user: users.first }, format: 'nmobile'
            expect(response).to be_successful
            response.body.should =~ /approvable_itil_changes/
            response.body.should =~ /approvable_tickets/
            response.body.should =~ /approvals/
        end
        it "when type is other than ticket and change - format:nmobile" do
            get :index, params: { per_page: 10, page: 1, types: %w(itil_problems itil_changes), type: 'itil_changes', current_user: users.first }, format: 'nmobile'
            expect(response).to be_successful
            response.body.should =~ /type_unavailable/
        end

        it "when type is other than ticket and change - format:json" do
          get :index, params: { per_page: 10, page: 1, types: %w(itil_problems itil_changes), type: 'itil_changes', current_user: users.first }, format: 'json'
          expect(response).to be_successful
          response.body.should =~ /type_unavailable/
        end

        it "when types is not present or types is not an array" do
          get :index, params: { per_page: 10, page: 1,  type: 'itil_changes', current_user: users.first }, format: 'nmobile'
          expect(response).to be_successful
          response.body.should =~ /unprocessable_entity/
          get :index, params: { per_page: 10, page: 1, types: 'itil_changes', type: 'itil_changes', current_user: users.first }, format: 'nmobile'
          expect(response).to be_successful
          response.body.should =~ /unprocessable_entity/
        end

        it "should render empty array when approval type is purchase order" do
            result = Public::ApprovalsController.new.send(:appovable_list_inclusions, 'purchaseorder')
            expect(result).to eq([])
        end
        context "esm_enhancements_enabled" do
          it "should render approvals format nmobile" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            allow_any_instance_of(Public::ApprovalsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:accessible_workspace).and_return(true)
            ws = Workspace.primary_workspace
            sr_ticket = create_ticket(ticket_type: 'Service Request', workspace_id: ws.display_id)
            tkt_approval = FactoryBot.create(:itil_approvals,
                                            user: @agent,
                                            member: @agent,
                                            approvable_id: sr_ticket.id,
                                            approvable_type: 'Helpdesk::Ticket',
                                            approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                            approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
            allow_any_instance_of(Public::ApprovalsController).to receive(:current_user).and_return(@agent)
            get :index, params: { per_page: 10, page: 1, types: %w[tickets itil_changes], current_user: @agent }, format: "nmobile"
            expect(response).to be_successful
            result = JSON.parse( response.body)
            expect(result["approvable_tickets"][0]["ticket"].keys).to include("priority")
            expect(result["approvable_tickets"][0]["ticket"].keys).to include("subject")
        end

          it "should render approvals format nmobile" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            allow_any_instance_of(Public::ApprovalsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:accessible_workspace).and_return(true)
            ws = Workspace.primary_workspace
            sr_ticket = create_ticket(ticket_type: 'Service Request', workspace_id: ws.display_id)
            tkt_approval = FactoryBot.create(:itil_approvals,
                                            user: @agent,
                                            member: @agent,
                                            approvable_id: sr_ticket.id,
                                            approvable_type: 'Helpdesk::Ticket',
                                            approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                            approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
            allow_any_instance_of(Public::ApprovalsController).to receive(:current_user).and_return(@agent)
            get :index, params: { per_page: 10, page: 1, types: %w[tickets itil_changes], type: 'ticket', current_user: @agent }, format: "nmobile"
            expect(response).to be_successful
         end
          it "should render approvals format nmobile" do
            admin = get_admin
            log_in(admin)

            ws = Workspace.primary_workspace
            change = create_change
            create_approval(approvable: change, member_id: admin.id, user: admin.id,
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
            get :index, params: { per_page: 10, page: 1, types: %w[tickets itil_changes], current_user: admin }, format: "nmobile"
            expect(response).to be_successful
            result = JSON.parse( response.body)
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("priority")
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("subject")
            expect(result["approvable_itil_changes"][0]["change"].keys).to include("requester")
         end
       end
    end

    describe 'Restricted group on ticket public approval url' do
        before_all do
            @restrict_group = create_group(@account, {restricted: true})
            @secret_group_ticket = create_ticket({ status: 2 }, @restrict_group)
            @view_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
                                              privilege_list: ["manage_tickets"]})
        end
        before(:each) do
            @account.add_feature(:secret_groups)
            allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return true
            @restrict_group.reload
            @restrict_group.restricted = true
            @restrict_group.save(validate: false)
        end

        after(:each) do
            allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return false
            allow_any_instance_of(Account).to receive(:restricted_groups_for_secondary_workspaces?).and_return(true)
            @account.remove_feature(:secret_groups)
        end

        context "Restricted group approval can be access" do
            it 'by approvers' do
                admin = get_admin
                admin.clear_unaccessible_group_cache
                log_in(admin)
                ticket_approval = FactoryBot.create(:itil_approvals, user: @agent, member: admin, approvable_id: @secret_group_ticket.id, approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
                token = ticket_approval.generate_jwt_token
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :show, params: { value: token, id: 'token' }, format: 'js'
                response.should be_redirect
                text = "helpdesk/tickets"
                response.body.should =~ /#{text}/
            end
        end

        context "Restricted group approval can be update" do
            it 'by approvers' do
                admin = get_admin
                log_in(admin)
                admin.clear_unaccessible_group_cache
                ticket_approval = FactoryBot.create(:itil_approvals, user: @agent, member: admin, approvable_id: @secret_group_ticket.id, approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
                token = ticket_approval.generate_jwt_token
                put :update, params: { itil_approval: { approval_status: approval.approval_status , remark: Faker::Lorem.paragraph }, value: token, id: 'token' }, format: 'js'
                expect(response).to be_successful
                response.should render_template "public/approvals/_update"
            end
        end

        context "Restricted group approval can't be access" do
            it "by group member" do
                group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
                group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: @restrict_group.id })
                group_view_agent.clear_unaccessible_group_cache
                log_in(group_view_agent)
                ticket_approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: @secret_group_ticket.id, approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
                token = ticket_approval.generate_jwt_token
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :show, params: { value: token, id: 'token' }, format: 'html'
                response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
            end
        end

        context "Restricted group approval can't be update" do
            it "by group member" do
                group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
                group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: @restrict_group.id })
                group_view_agent.clear_unaccessible_group_cache
                log_in(group_view_agent)
                ticket_approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: @secret_group_ticket.id, approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
                token = ticket_approval.generate_jwt_token
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :update, params: { itil_approval: {approval_status: approval.approval_status , remark: Faker::Lorem.paragraph}, value: token, id: 'token' }, format: 'html'
                response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
            end
        end

        context 'Approvals microservice cases' do
            def client_type
                Approvals::V1::Private::Client
            end

            def service_name
                :Private
            end

            def rpc_name
                :FilterSingleApproval
            end

            before(:each) do
                @account.add_feature(:secret_groups)
                allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
                allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
                @restrict_group.reload
                @restrict_group.restricted = true
                @restrict_group.save(validate: false)
            end

            after(:each) do
                allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(false)
                allow_any_instance_of(Account).to receive(:restricted_groups_for_secondary_workspaces?).and_return(true)
                @account.remove_feature(:secret_groups)
            end

            it 'Restricted group approval can be accessed by approvers' do
                admin = get_admin
                admin.clear_unaccessible_group_cache
                log_in(admin)
                mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: @secret_group_ticket.id, approvable_type: @secret_group_ticket.class.name }) }
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
                response.should be_redirect
                text = 'helpdesk/tickets'
                response.body.should =~ /#{text}/
            end

            it 'Restricted group approval can be updated by approvers' do
                admin = get_admin
                admin.clear_unaccessible_group_cache
                log_in(admin)
                mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: @secret_group_ticket.id, approvable_type: @secret_group_ticket.class.name }) }
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/UpdatePublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :update, params: { itil_approval: { approval_status: approval.approval_status, remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'js'
                expect(response).to be_successful
                response.should render_template 'public/approvals/_update'
            end

            it 'Restricted group approval cannot be accessed by group members' do
                group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
                group_view_agent = add_agent(@account, { user_roles_attributes: group_role_arr, group_id: @restrict_group.id })
                group_view_agent.clear_unaccessible_group_cache
                log_in(group_view_agent)
                mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: @secret_group_ticket.id, approvable_type: @secret_group_ticket.class.name, user_id: @agent.id, member_id: users.first.id }) }
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ "approval": {} }, client_output_class))
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
                response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
            end

            it 'Restricted group approval cannot be updated by group members' do
                group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
                group_view_agent = add_agent(@account, { user_roles_attributes: group_role_arr, group_id: @restrict_group.id })
                group_view_agent.clear_unaccessible_group_cache
                log_in(group_view_agent)
                mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: @secret_group_ticket.id, approvable_type: @secret_group_ticket.class.name, user_id: @agent.id, member_id: users.first.id }) }
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/UpdatePublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
                GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ "approval": {} }, client_output_class))
                allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
                put :update, params: { itil_approval: { approval_status: approval.approval_status, remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'html'
                response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
            end
        end
    end

    describe 'Restricted group on ticket public approval url' do
        before_all do
            @account.features.secret_groups.create
            @restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
        end

        it "cannot be accessed by users other than actual approvers " do
            non_approver_agent = add_test_agent(@account)
            rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: @restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: non_approver_agent.id, actionable_method: 0)
            rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            log_in(non_approver_agent)
            token = rest_group_approval.generate_jwt_token
            put :show, params: { value: token, id: 'token' }, format: 'html'
            response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
        end

        it "cannot be accessed by users other than actual approvers if public URL is restricted for current Account " do
          non_approver_agent = add_test_agent(@account)
          rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: @restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: non_approver_agent.id, actionable_method: 0)
          rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          log_in(non_approver_agent)
          token = rest_group_approval.generate_jwt_token
          allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(true)
          put :show, params: { value: token, id: 'token' }, format: 'html'
          response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
        end

        it "should approve the approval and mapping entry and create members in the groups when approval is approved" do
          allow_any_instance_of(Account).to receive(:msp_enabled?).and_return('true')
          @account.features.secret_groups.create
          member_agent = add_test_agent(@account)
          restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id, member_agent.id], leader_list: [@agent.id, member_agent.id]})
          log_in(@agent)
          rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
          rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          allow_any_instance_of(Group).to receive(:leaders).and_return(restricted_group.leaders)
          token = rest_group_approval.generate_jwt_token
          put :update, params: { itil_approval: {approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] , remark: Faker::Lorem.paragraph }, current_view: "public_view", value: token, id: 'token' }, format: 'js'
          rest_group_approval_mapping.reload.approval_status.should eql(1)
          rest_group_approval.reload.approval_status.should eql(1)
          restricted_group.agents.count.should eql(2)
        end

        it "should approve the approval and mapping entry and create members in the groups when approval is approved - group disable_approval" do
          allow_any_instance_of(Account).to receive(:msp_enabled?).and_return('true')
          @account.features.secret_groups.create
          member_agent = add_test_agent(@account)
          restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id, member_agent.id], leader_list: [@agent.id, member_agent.id]})
          log_in(@agent)
          rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 5)
          rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          allow_any_instance_of(Group).to receive(:leaders).and_return(restricted_group.leaders)
          token = rest_group_approval.generate_jwt_token
          put :update, params: { itil_approval: {approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] , remark: Faker::Lorem.paragraph }, current_view: "public_view", value: token, id: 'token' }, format: 'js'
          rest_group_approval_mapping.reload.approval_status.should eql(1)
          rest_group_approval.reload.approval_status.should eql(1)
          restricted_group.agents.count.should eql(2)
          rest_group_approval_mapping.action_type.should eql(:disable)
        end

        it "should approve the approval and mapping entry and create members in the groups when approval is approved - sandbox_account" do
          allow_any_instance_of(Account).to receive(:is_sandbox_account?).and_return('true')
          allow_any_instance_of(Account).to receive(:fetch_prod_account_id).and_return(@account.id)
          allow_any_instance_of(Account).to receive(:msp_enabled?).and_return('true')
          @account.features.secret_groups.create
          member_agent = add_test_agent(@account)
          restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id, member_agent.id], leader_list: [@agent.id, member_agent.id]})
          log_in(@agent)
          rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
          rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          allow_any_instance_of(Group).to receive(:leaders).and_return(restricted_group.leaders)
          token = rest_group_approval.generate_jwt_token
          put :update, params: { itil_approval: {approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] , remark: Faker::Lorem.paragraph }, current_view: "public_view", value: token, id: 'token' }, format: 'js'
          rest_group_approval_mapping.reload.approval_status.should eql(1)
          rest_group_approval.reload.approval_status.should eql(1)
          restricted_group.agents.count.should eql(2)
        end

        it "should reject the approval and mapping entry and not create members in the groups when approval is rejected" do
            log_in(@agent)
            member_agent = add_test_agent(@account)
            restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
            rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
            rest_group_approval = FactoryBot.create(:itil_approvals, user: users.first, member: @agent, approvable_id: rest_group_approval_mapping.id, approvable_type: "ApprovalModuleMapping", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            token = rest_group_approval.generate_jwt_token
            put :update, params: { itil_approval: {approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] , remark: Faker::Lorem.paragraph }, current_view: "public_view", value: token, id: 'token' }, format: 'js'
            rest_group_approval_mapping.reload.approval_status.should eql(2)
            rest_group_approval.reload.approval_status.should eql(2)
            restricted_group.agents.count.should eql(1)
        end

    end

    it 'approval module mapping drop' do
        restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
        agent = add_test_agent(@account)
        approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: agent.id, actionable_method: 0)
        approval_mapping_drop = approval_mapping.to_liquid
        approval_mapping_drop.subject.eql?(approval_mapping.subject)
        approval_mapping_drop.type.eql?('ApprovalModuleMapping')
    end

  it 'check whether the added_agent is a member' do
    restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
    agent = add_test_agent(@account)
    approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: agent.id, actionable_method: 0)
    approval_mapping.save
    approval_mapping.added_agent_type.should eql(:member)
  end

  it 'check whether the added_agent is an observer' do
    restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
    agent = add_test_agent(@account)
    approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: "Group", approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: agent.id, actionable_method: 1)
    approval_mapping.save
    approval_mapping.added_agent_type.should eql(:observer)
  end

    describe 'archived workspace' do
        it "should render approval cancelled when workspace is archived " do
                ws = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)
            Workspace.primary_workspace.make_current
            Workspace.current.clear_all_ticket_custom_fields
            all_ticket_custom_fields_value = Workspace.current.all_ticket_custom_fields.each { |field| field.update(workspace_id: Workspace.current.display_id) }
            allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
            allow_any_instance_of(Workspace).to receive(:all_ticket_custom_fields).and_return(all_ticket_custom_fields_value)
            allow_any_instance_of(Public::ApprovalsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:accessible_workspace).and_return(true)
            ticket = create_ticket(ticket_type: 'Incident', workspace_id: Workspace.primary_workspace.display_id)
            approval = FactoryBot.create(:itil_approvals,
                user: @agent,
                member: @agent,
                approvable_id: ticket.id,
                approvable_type: 'Helpdesk::Ticket',
                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
            allow_any_instance_of(Public::ApprovalsController).to receive(:current_user).and_return(@agent)
            token = approval.generate_jwt_token
            allow_any_instance_of(Account).to receive(:archived_ws_ids_from_cache).and_return([ws.display_id])
            ticket.workspace_id = ws.display_id
            ticket.save(validate: false)
            put :show, params: { value: token, id: 'token' }, format: 'html'
            expect(response).to be_successful
            response.body.should =~ /Cancelled/
        ensure
            ws.destroy!

        end

        it "should render approval cancelled when approvable is nil" do
                allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
            allow_any_instance_of(Public::ApprovalsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Public::ApprovalsController).to receive(:accessible_workspace).and_return(true)
            ws = Workspace.primary_workspace
            ticket = create_ticket(ticket_type: 'Incident', workspace_id: ws.display_id)
            approval = FactoryBot.create(:itil_approvals,
                user: @agent,
                member: @agent,
                approvable_id: ticket.id,
                approvable_type: 'Helpdesk::Ticket',
                approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
            allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
            allow_any_instance_of(Public::ApprovalsController).to receive(:current_user).and_return(@agent)
            allow_any_instance_of(Itil::Approval).to receive(:approvable).and_return(nil)
            token = approval.generate_jwt_token
            get :show, params: { value: token, id: 'token' , action: 'show'}, format: 'html'
            expect(response).to be_successful
            response.body.should =~ /Cancelled/
        end
    end

  describe 'Approvals microservice cases' do
    context 'View Public Approval Cases' do

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :ViewPublicApproval
      end

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      it 'should redirect to ticket page', testID: '61693332' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
        response.should be_redirect
        expected_url = "#{@account.host}/helpdesk/tickets/#{ticket.display_id}"
        expect(response.body).to match(%r{<a href=["']https?://#{Regexp.escape(expected_url)}["']>redirected</a>})
      end

      it 'should render cancelled approval page' do
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ approval: {}, meta: { public_approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] } }, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        response.body.should =~ /The approval request is cancelled/
      end

      it 'should not load approval details if the approval does not belong to the current user when public_url_restricted flag is enabled', testID: %w(61651964 61658115 61669980 61651963 61658115 61670085)  do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        response.body.should =~ /Sorry! Looks like you don&#39\;t have access to approve this ticket/
      end

      it 'should not load change approval details if the approval does not belong to the current user when public_url_restricted flag is enabled', testID: '61651965'  do
        itil_change = create_change
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: itil_change.id, approvable_type: itil_change.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        response.body.should =~ /Sorry! Looks like you don&#39\;t have access to approve this change/
      end

      it 'should redirect to change page' do
        itil_change = create_change
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: itil_change.id, approvable_type: itil_change.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token', do_not_redirect_to_approvable: true }, format: 'js'
        response.should be_redirect
        expected_url = "#{@account.host}/itil/changes/#{itil_change.display_id}"
        expect(response.body).to match(%r{<a href=["']https?://#{Regexp.escape(expected_url)}["']>redirected</a>})
      end

      it 'should redirect to purchase order page - agent portal page' do
        vendor = Itil::Vendor.first
        login_admin
        @account.purchase_order_form.delete if @account.purchase_order_form.present?
        @account.remove_features(%w(purchase_order))
        @account.add_features(%w(purchase_order))
        purchase_order = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details',
                                                   shipping_address: 'abc', billing_same_as_shipping: true, currency_code: 'USD', conversion_rate: 1.0, user_id: @agent.id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: purchase_order.id, approvable_type: purchase_order.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
        response.should be_redirect
        Pom::PurchaseOrder.destroy_all
      end

      it 'should redirect to purchase order page - public approvals page' do
        vendor = Itil::Vendor.first
        @account.purchase_order_form.delete if @account.purchase_order_form.present?
        @account.remove_features(%w(purchase_order))
        @account.add_features(%w(purchase_order))
        purchase_order = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details',
                                                   shipping_address: 'abc', billing_same_as_shipping: true, currency_code: 'USD', conversion_rate: 1.0, user_id: @agent.id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: purchase_order.id, approvable_type: purchase_order.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
        response.body.should =~ /po-approvals-tabs/
      end

      it 'when format is html' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name, user_id: @agent.id, member_id: @agent.id }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        expect(response).to be_successful
        response.body.should =~ /Confirm Approval/
      end

      it 'should render new approval enhancement page' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name, user_id: @agent.id, member_id: @agent.id }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: :html
        expect(response).to be_successful
        expect(response.body).to match(/class=\"btn remark_toggle\"/)
      end

      it 'should render new approval enhancement page with no approve/reject icon when user is assumed' do
        session[:original_user] = @agent.id
        session[:assumed_user] = users.first.id
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name, member_id: users.first.id, user_id: @agent.id }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: :html
        expect(response).to be_successful
        expect(response.body).not_to match(/class=\"btn remark_toggle\"/)
      ensure
        session.delete(:original_user)
        session.delete(:assumed_user)
      end

      it 'should render json when format is nmobile' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: 'nmobile'
        response.body.should =~ /approval/
        expect(response).to be_successful
      end

      it 'should render json when format is nmobile and current_user' do
        # token = approval.generate_jwt_token
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: 'nmobile'
        response.body.should =~ /approvable_type/
        expect(response).to be_successful
      end

      it 'should render json when format is js, render_item_show is false and approvable_type is purchase_order' do
        vendor = Itil::Vendor.first
        login_admin
        @account.purchase_order_form.delete if @account.purchase_order_form.present?
        @account.remove_features(%w(purchase_order))
        @account.add_features(%w(purchase_order))
        purchase_order = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details',
                                                   shipping_address: 'abc', billing_same_as_shipping: true, currency_code: 'USD', conversion_rate: 1.0, user_id: @agent.id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: purchase_order.id, approvable_type: purchase_order.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:render_item_show?).and_return(false)
        allow_any_instance_of(Pom::PurchaseOrder).to receive(:active_fields).and_return([])
        put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
        response.should render_template 'public/approvals/show'
      end

      it "when format is html and parent is ApprovalModuleMapping" do
        log_in(@agent)
        member_agent = add_test_agent(@account)
        restricted_group = create_group_with_agents(@account, { restricted: true, agent_list: [@agent.id], leader_list: [@agent.id] })
        rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: 'Group', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
        allow(@controller).to receive(:render_item_show?).and_return(true)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: rest_group_approval_mapping.id, approvable_type: rest_group_approval_mapping.class.name, user_id: @agent.id, member_id: @agent.id }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token' }, format: 'js'
        expect(response).to be_successful
        response.should render_template 'public/approvals/show'
      end

      it 'should render json when format is nmobile and do_not_redirect_to_approvable is true' do
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        allow(@controller).to receive(:render_item_show?).and_return(true)
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :show, params: { value: 'test_token', id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
        expect(JSON.parse(response.body).keys).to include('approval')
        expect(JSON.parse(response.body)['approval']).to_not eq(nil)
        expect(response).to be_successful
      end

      it 'should render 404 error when approvals microservice returns 404' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        expect(response.status).to eq(404)
      end

      it 'should return empty item when approvals microservice returns 400' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::INVALID_ARGUMENT, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        allow_any_instance_of(Public::ApprovalsController).to receive(:render_item_show?).and_return(true)
        put :show, params: { value: 'test_token', id: 'token' }, format: 'html'
        response.body.should =~ /The approval request has progressed to the next level of approval/
      end
    end

    context 'Update Public Approval Cases' do
      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :UpdatePublicApproval
      end

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      it 'should render update when format is js' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: { itil_approval: { approval_status: Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:approved], remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'js'
        expect(response).to be_successful
        response.should render_template 'public/approvals/_update'
      end

      it 'should render update when purchase order format is js' do
        vendor = Itil::Vendor.first
        login_admin
        @account.purchase_order_form.delete if @account.purchase_order_form.present?
        @account.remove_features(%w(purchase_order))
        @account.add_features(%w(purchase_order))
        purchase_order = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-1', vendor_id: vendor.id, vendor_details: 'vendor details',
                                                   shipping_address: 'abc', billing_same_as_shipping: true, currency_code: 'USD', conversion_rate: 1.0, user_id: @agent.id)
        po_approval = FactoryBot.create(:itil_approvals,
                                         user: @agent,
                                         member: @agent,
                                         approvable_id: purchase_order.id,
                                         approvable_type: 'Pom::PurchaseOrder',
                                         approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                         approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
                                         )
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: purchase_order.id, approvable_type: purchase_order.class.name, product_id: po_approval.id }) }
        GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: { itil_approval: { approval_status: Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:approved], remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'js'
        expect(response).to be_successful
        Pom::PurchaseOrder.destroy_all
      end

      it 'when format is nmobile' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: { itil_approval: {approval_status: Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:approved], remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'nmobile'
        json_response['success'].should be_truthy
        expect(response).to be_successful
      end

      it 'when item is not saved and format is nmobile' do
        workspace = Workspace.primary_workspace
        ticket = create_ticket(ticket_type: 'Incident', workspace_id: workspace.display_id)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::INVALID_ARGUMENT, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request("#{Itil::ApprovalsMicroserviceHelper::RPC_BASE_PATH}.#{service_name}/ViewPublicApproval").to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_type::SERVICE.rpc_descs[:ViewPublicApproval].output))
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        put :update, params: { itil_approval: { approval_status: Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:approved], remark: Faker::Lorem.paragraph }, value: 'test_token', id: 'token' }, format: 'nmobile'
        json_response['success'].should be_falsey
        response.body.should =~ /errors/
      end
    end

    describe 'custom field values must be rendered in public approval page' do
      before(:each) do
        @field_options = {}
        @field_options[:meta] = {}
        @field_options[:meta][:visible_in_approvals_page] = true
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        allow(@controller).to receive(:render_item_show?).and_return(true)
        @account.clear_ticket_fields_from_cache
        @account.clear_change_fields_from_cache
      end
      it 'if multi lookup field is agent, agent name should be rendered for change' do
        custom_field = create_change_multi_lookup_field
        field_options = custom_field.field_options
        field_options[:meta] = custom_field.field_options[:meta].merge!(@field_options[:meta])
        custom_field.write_attribute('field_options', field_options.to_json)
        custom_field.save
        change = create_change(custom_field: { "#{custom_field.name}" => [@agent.id]})
        approval = approval_create(change)
        token = approval.generate_jwt_token
        put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
        result = JSON.parse(response.body)
        expect(result.keys).to include('approval')
        expect( result['approval']['approvable']['custom_fields']).to_not eq({})
        expect( result['approval']['approvable']['custom_fields'][0]['value']).to eq(@agent.name)
      end

      it 'if multi lookup field is agent, agent name should be rendered for ticket' do
        custom_field = create_multi_lookup_field({meta: @field_options[:meta]})
        ticket1 = create_ticket(custom_field: { "#{custom_field.name}" => [@agent.id]})
        approval = FactoryBot.create(:itil_approvals,
                       user: @agent,
                       member: users.first,
                       approvable_id: ticket1.id,
                       approvable_type: 'Helpdesk::Ticket',
                       approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                       approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        token = approval.generate_jwt_token
        put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
        result = JSON.parse(response.body)
        expect(result.keys).to include('approval')
        expect( result['approval']['approvable']['custom_fields']).to_not eq({})
        expect( result['approval']['approvable']['custom_fields'][0]['value']).to eq(@agent.name)
      end

      it 'if lookup field is agent, agent name should be rendered for change' do
        custom_field = create_change_lookup_field
        field_options = custom_field.field_options
        field_options[:meta] = custom_field.field_options[:meta].merge!(@field_options[:meta])
        custom_field.write_attribute('field_options', field_options.to_json)
        custom_field.save
        change = create_change(custom_field: { "#{custom_field.name}" => @agent.id})
        approval = approval_create(change)
        token = approval.generate_jwt_token
        put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
        result = JSON.parse(response.body)
        expect(result.keys).to include('approval')
        expect( result['approval']['approvable']['custom_fields']).to_not eq({})
        expect( result['approval']['approvable']['custom_fields'][0]['value']).to eq(@agent.name)
      end

      it 'if multi lookup field is agent, agent name should be rendered for ticket' do
        custom_field = create_ticket_lookup_field
        field_options = custom_field.field_options
        field_options[:meta] = @field_options[:meta]
        custom_field.write_attribute('field_options', field_options)
        custom_field.save
        ticket1 = create_ticket(custom_field: { "#{custom_field.name}" => @agent.id})
        approval = FactoryBot.create(:itil_approvals,
                       user: @agent,
                       member: users.first,
                       approvable_id: ticket1.id,
                       approvable_type: 'Helpdesk::Ticket',
                       approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                       approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        token = approval.generate_jwt_token
        put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'
        result = JSON.parse(response.body)
        expect(result.keys).to include('approval')
        expect( result['approval']['approvable']['custom_fields']).to_not eq({})
        expect( result['approval']['approvable']['custom_fields'][0]['value']).to eq(@agent.name)
      end
    end
  end

  private

    def set_category_field_value(change)
      category = Faker::Lorem.characters(number: 10)
      sub_category = Faker::Lorem.characters(number: 10)
      change.sub_category = sub_category
      change.category = category
      change.save!
      {category: category, sub_category: sub_category}
    end

    def approval_create(change)
      approval = create_approval(approvable: change)
      approval.remark = []
      approval.save!
      approval
    end
end
