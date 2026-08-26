# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Change::PlanningFieldsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include RolesHelper
  include GroupHelper
  include Itil::ChangeHelper
  include Itil::ApiPlanningFieldsHelper
  include AttachmentHelper
  include StateFlowHelper

  def wrap_cname(params)
    { planning_field: params }
  end

  before(:each) do
    setup
  end

  before(:each) do
    stub_private_api
  end

  after(:each) do
    stub_public_api
  end

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  let(:pf_table_name) { 'change_impact' }

  describe 'Change planning fields' do

    it_behaves_like 'itil_planning_fields', module_name: :change

    context 'private index API' do
      it 'should fetch empty planning fields of new change' do
        test_obj = create_change
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['change_planning_fields']).to be_eql([])
      ensure
        test_obj.destroy
      end

      it 'should fetch reason planning field of change' do
        # 1 type populated.
        test_obj = create_change
        %w(change_reason).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.change_reason], view: :private_planning_field, root: :change_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch reason & impact planning field of change' do
        # 2 types populated.
        test_obj = create_change
        %w(change_reason change_impact).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.change_reason, test_obj.change_impact], view: :private_planning_field, root: :change_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch reason & impact & plan planning field of change' do
        # All 3 types populated.
        test_obj = create_change
        %w(change_reason change_impact change_plan).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.change_reason, test_obj.change_impact, test_obj.change_plan], view: :private_planning_field, root: :change_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch reason & impact, change & backout plan planning field of change' do
        # All 4 types populated.
        test_obj = create_change
        %w(change_reason change_impact change_plan backout_plan).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.change_reason, test_obj.change_impact, test_obj.change_plan, test_obj.backout_plan], view: :private_planning_field, root: :change_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch custom planning fields for a change' do
        cpf = custom_planning_field
        test_obj = create_change
        build_planning_field(test_obj, nil, cpf)
        get :index, controller_params(index_cntr_params(test_obj, 'itil_changes'))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.change_analysis_plans.first], view: :private_planning_field, root: :change_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
        cpf.destroy
        @account.clear_change_planning_fields_from_cache
      end
    end

    context 'private create API' do
      %w(change_reason change_impact change_plan backout_plan).each do |type|
        it "should not allow to create #{type} if description field is missing" do
          test_obj = create_change
          post :create, construct_params(cntr_params(type, test_obj, 'itil_changes'), update_attachment_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          test_obj.destroy
        end

        it "should not allow to create #{type} when field is locked" do
          state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
          state_flow.state_properties = { 'field_lock_config': { '1': [Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[type.to_sym]] } }
          state_flow.save

          change_item = create_change
          change_item.update(state_flow_id: state_flow.id)

          post :create, construct_params(cntr_params(type, change_item, 'itil_changes'), update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('planning_field', nil, append_msg: :change_lifecycle_error, code: :violated_change_lifecycle)])
        end

        it "should create #{type} of change without attachment" do
          test_obj = create_change
          post :create, construct_params(cntr_params(type, test_obj, 'itil_changes'), update_param)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          json = Itil::PlanningBlueprint.render_as_json(test_obj.safe_send(type), view: :private_planning_field, root: :change_planning_field)
          expect(JSON.parse(response.body)).to be_eql(json)

          obj = test_obj.safe_send(type)
          expect(obj.description_html).to be_eql(update_param[:description])

          # Creating same type again should fail for all type of planning field
          post :create, construct_params(cntr_params(type, test_obj, 'itil_changes'), update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          test_obj.destroy
        end
      end

      it 'should create planning field of changee with attachment' do
        test_obj = create_change
        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment
        expect(attachment).not_to be_nil
        expect(attachment.attachable_id).to be_nil
        expect(attachment.attachable_type).to eql('UserDraft')

        # Should pass if we update a change with UserDraft attachment.
        post :create, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        attachment.reload.attachable_type.should be_eql('Itil::ChangeReason')
        attachment.reload.attachable_id.should be_eql(test_obj.change_reason.id)

        # Should not update already attached attachment.
        test_obj1 = create_change
        post :create, construct_params(cntr_params('change_impact', test_obj1, 'itil_changes'), update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        attachment.reload.attachable_type.should be_eql('Itil::ChangeReason')
        attachment.reload.attachable_id.should be_eql(test_obj.change_reason.id)
      ensure
        test_obj.destroy
        attachment.destroy
      end

      it 'should create planning field even if attachment param is empty' do
        test_obj = create_change
        post :create, construct_params(cntr_params('change_impact', test_obj, 'itil_changes'), update_params('<div>test with attachment</div>', []))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        json = Itil::PlanningBlueprint.render_as_json(test_obj.safe_send('change_impact'), view: :private_planning_field, root: :change_planning_field)
        expect(JSON.parse(response.body)).to be_eql(json)

        obj = test_obj.safe_send('change_impact')
        expect(obj.description_html).to be_eql('<div>test with attachment</div>')
      ensure
        test_obj.destroy
      end

      it 'should create custom planning field' do
        pf_name = "cf_#{Time.now.to_i}"
        cpf = custom_planning_field("#{pf_name}_#{@account.id}")
        test_obj = create_change
        allow_any_instance_of(Workspace).to receive(:change_planning_fields_from_cache).and_return(@account.change_planning_fields_from_cache)
        post :create, construct_params(cntr_params(pf_name, test_obj, 'itil_changes'), update_params('<div>test with attachment</div>', []))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        json = Itil::PlanningBlueprint.render_as_json(test_obj.change_analysis_plans.first, view: :private_planning_field, root: :change_planning_field)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
        cpf.destroy
        @account.clear_change_planning_fields_from_cache
      end

      it 'should not allow to create custom planning field when field is locked' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { 'field_lock_config': { '1': [Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[:change_reason]] } }
        state_flow.save
        test_obj.update(state_flow_id: state_flow.id)
        post :create, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_param)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        test_obj.destroy
      end

      it 'should throw error if create planning field fails' do
        test_obj = create_change

        allow_any_instance_of(Itil::ChangeReason).to receive(:save).and_return(false)
        post :create, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_param)
        expect(response).to have_http_status(500)
      ensure
        test_obj.destroy
      end
    end

    context 'private update API' do
      it 'should throw error if update planning field fails' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')

        allow_any_instance_of(Itil::ChangeReason).to receive(:update).and_return(false)
        put :update, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_param)
        expect(response).to have_http_status(500)
      ensure
        test_obj.destroy
      end

      it 'should not allow update planing fields when field is locked' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')

        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { 'field_lock_config': { '1': [Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[:change_reason]] } }
        state_flow.save
        test_obj.update(state_flow_id: state_flow.id)

        put :update, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_param)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not update planning field is planning field is not yet created' do
        test_obj = create_change
        %w(change_reason change_impact change_plan backout_plan).each do |type|
          put :update, construct_params(cntr_params(type, test_obj, 'itil_changes'), update_params('<div>Test updated content</div>', []))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      ensure
        test_obj.destroy
      end

      it 'should update planning field even if description field is not passed' do
        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment

        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')

        put :update, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_attachment_param([attachment.id]))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        test_obj.destroy
        attachment.destroy
      end

      it 'should update planning field even if attachment param is empty' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')

        put :update, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_params('<div>Test updated content</div>', []))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        json = Itil::PlanningBlueprint.render_as_json(test_obj.reload.safe_send('change_reason'), view: :private_planning_field, root: :change_planning_field)
        expect(JSON.parse(response.body)).to be_eql(json)

        obj = test_obj.safe_send('change_reason')
        expect(obj.description_html).to be_eql('<div>Test updated content</div>')
      ensure
        test_obj.destroy
      end

      it 'should not update planning field of change with max size attachment limit breached' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')

        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment

        # Stub max attachment limit
        allow_any_instance_of(Helpdesk::Attachment).to receive(:content_file_size).and_return(AccountConstants.max_attachment_size_bytes + 1)

        # Should fail if we update a change with attachment size greater than limit.
        put :update, construct_params(cntr_params('change_reason', test_obj, 'itil_changes'), update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'Total attachment(s) size is 41943041, it should not exceed 41943040', 'invalid_size'))

        # Attachment should be not updated.
        expect(attachment.reload.attachable_id).to be_nil
        expect(attachment.reload.attachable_type).to eql('UserDraft')
      ensure
        attachment.destroy
      end
    end

    context 'private destroy API' do

      it 'should not allow destroy when field is locked' do
        test_obj = create_change
        build_planning_field(test_obj, 'change_reason')
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { 'field_lock_config': { '1': [Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[:change_reason]] } }
        state_flow.save
        test_obj.update(state_flow_id: state_flow.id)
        delete :destroy, construct_params({ change_id: test_obj.display_id, id: 'change_reason', type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('planning_field', nil, append_msg: :change_lifecycle_error, code: :violated_change_lifecycle)])
      end
    end
  end
end
