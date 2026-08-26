# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Problem::PlanningFieldsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include RolesHelper
  include GroupHelper
  include Itil::ProblemHelper
  include Itil::ApiPlanningFieldsHelper
  include AttachmentHelper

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

  let(:problem) { create_problem }

  let(:user) { add_test_agent(@account) }

  let(:pf_table_name) { 'problem_impact' }

  describe 'Problem planning fields' do

    it_behaves_like 'itil_planning_fields', module_name: :problem

    context 'private index API' do
      it 'should fetch empty planning fields of new problem' do
        test_obj = create_problem
        get :index, controller_params(index_cntr_params(test_obj))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['problem_planning_fields']).to be_eql([])
      ensure
        test_obj.destroy
      end

      it 'should fetch cause planning field of problem' do
        # 1 type populated.
        test_obj = create_problem
        %w(problem_cause).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.problem_cause], view: :private_planning_field, root: :problem_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch cause & impact planning field of problem' do
        # 2 types populated.
        test_obj = create_problem
        %w(problem_cause problem_impact).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.problem_cause, test_obj.problem_impact], view: :private_planning_field, root: :problem_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end

      it 'should fetch cause & impact & symptom planning field of problem' do
        # All 3 types populated.
        test_obj = create_problem
        %w(problem_cause problem_impact problem_symptom).each do |type|
          build_planning_field(test_obj, type)
        end
        get :index, controller_params(index_cntr_params(test_obj))
        json = Itil::PlanningBlueprint.render_as_json([test_obj.problem_cause, test_obj.problem_impact, test_obj.problem_symptom], view: :private_planning_field, root: :problem_planning_fields)
        expect(JSON.parse(response.body)).to be_eql(json)
      ensure
        test_obj.destroy
      end
    end

    context 'private create API' do
      %w(problem_cause problem_impact problem_symptom).each do |type|
        it "should not allow to create #{type} if description field is missing" do
          test_obj = create_problem
          post :create, construct_params(cntr_params(type, test_obj), update_attachment_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          test_obj.destroy
        end

        it "should create #{type} of problem without attachment" do
          test_obj = create_problem
          post :create, construct_params(cntr_params(type, test_obj), update_param)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          json = Itil::PlanningBlueprint.render_as_json(test_obj.safe_send(type), view: :private_planning_field, root: :problem_planning_field)
          expect(JSON.parse(response.body)).to be_eql(json)

          obj = test_obj.safe_send(type)
          expect(obj.description_html).to be_eql(update_param[:description])

          # Creating same type again should fail for all type of planning field
          post :create, construct_params(cntr_params(type, test_obj), update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          test_obj.destroy
        end
      end

      it 'should create planning field of problem with attachment' do
        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment
        expect(attachment).not_to be_nil
        expect(attachment.attachable_id).to be_nil
        expect(attachment.attachable_type).to eql('UserDraft')

        # Should pass if we update a problem with UserDraft attachment.
        post :create, construct_params(cntr_params, update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        attachment.reload.attachable_type.should be_eql('Itil::ProblemCause')
        attachment.reload.attachable_id.should be_eql(problem.problem_cause.id)

        # Should not update already attached attachment.
        test_obj = create_problem
        post :create, construct_params(cntr_params('problem_impact', test_obj), update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        attachment.reload.attachable_type.should be_eql('Itil::ProblemCause')
        attachment.reload.attachable_id.should be_eql(problem.problem_cause.id)
      ensure
        test_obj.destroy
        attachment.destroy
      end

      it 'should create planning field even if attachment param is empty' do
        test_obj = create_problem
        post :create, construct_params(cntr_params('problem_symptom', test_obj), update_params('<div>test with attachment</div>', []))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        json = Itil::PlanningBlueprint.render_as_json(test_obj.safe_send('problem_symptom'), view: :private_planning_field, root: :problem_planning_field)
        expect(JSON.parse(response.body)).to be_eql(json)

        obj = test_obj.safe_send('problem_symptom')
        expect(obj.description_html).to be_eql('<div>test with attachment</div>')
      ensure
        test_obj.destroy
      end

      it 'should throw error if create planning field fails' do
        test_obj = create_problem

        allow_any_instance_of(Itil::ProblemSymptom).to receive(:save).and_return(false)
        post :create, construct_params(cntr_params('problem_symptom', test_obj), update_param)
        expect(response).to have_http_status(500)
      ensure
        test_obj.destroy
      end
    end

    context 'private update API' do
      it 'should throw error if update planning field fails' do
        # Add symptom for problem
        test_obj = create_problem
        build_planning_field(test_obj, 'problem_symptom')

        allow_any_instance_of(Itil::ProblemSymptom).to receive(:update).and_return(false)
        put :update, construct_params(cntr_params('problem_symptom', test_obj), update_param)
        expect(response).to have_http_status(500)
      ensure
        test_obj.destroy
      end

      it 'should not update planning field is planning field is not yet created' do
        test_obj = create_problem
        %w(problem_cause problem_impact problem_symptom).each do |type|
          put :update, construct_params(cntr_params(type, test_obj), update_params('<div>Test updated content</div>', []))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      ensure
        test_obj.destroy
      end

      it 'should update planning field even if description field is not passed' do
        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment

        test_obj = create_problem
        build_planning_field(test_obj, 'problem_symptom')

        put :update, construct_params(cntr_params('problem_symptom', test_obj), update_attachment_param([attachment.id]))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        test_obj.destroy
        attachment.destroy
      end

      it 'should update planning field even if attachment param is empty' do
        # Add symptom for problem
        test_obj = create_problem
        build_planning_field(test_obj, 'problem_symptom')

        put :update, construct_params(cntr_params('problem_symptom', test_obj), update_params('<div>Test updated content</div>', []))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        json = Itil::PlanningBlueprint.render_as_json(test_obj.reload.safe_send('problem_symptom'), view: :private_planning_field, root: :problem_planning_field)
        expect(JSON.parse(response.body)).to be_eql(json)

        obj = test_obj.safe_send('problem_symptom')
        expect(obj.description_html).to be_eql('<div>Test updated content</div>')
      ensure
        test_obj.destroy
      end

      it 'should not update planning field of problem with max size attachment limit breached' do
        test_obj = create_problem
        build_planning_field(test_obj, 'problem_symptom')

        # Create attachment for the planning field.
        stub_attachment_virus_check
        attachment = create_user_draft_attachment

        # Stub max attachment limit
        allow_any_instance_of(Helpdesk::Attachment).to receive(:content_file_size).and_return(AccountConstants.max_attachment_size_bytes + 1)

        # Should fail if we update a problem with attachment size greater than limit.
        put :update, construct_params(cntr_params('problem_symptom', test_obj), update_params('<div>test with attachment</div>', [attachment.id]))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'Total attachment(s) size is 41943041, it should not exceed 41943040', 'invalid_size'))

        # Attachment should be not updated.
        expect(attachment.reload.attachable_id).to be_nil
        expect(attachment.reload.attachable_type).to eql('UserDraft')
      ensure
        attachment.destroy
      end
    end
  end
end
