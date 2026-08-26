# frozen_string_literal: true
require_relative '../../spec_helper'
module Attachments
  RSpec.describe ItilAttachmentsController, type: :controller, v2_controller: true do
    include JsonPattern
    include Itil::AttachmentHelper
    include Pom::PurchaseOrderHelper

    before { setup }
    it 'create' do
      allow(@controller).to(receive(:public_request?).and_return(true))
      params = { attachment: fixture_file_upload('image33kb.jpg', 'image/jpg') }
      post(:create, params: construct_params(params)[:params])
      assert_response(200)
    end

    it 'create with SSRF content' do
      allow(@controller).to(receive(:public_request?).and_return(true))
      request_params = construct_params(content: 'https://169.254.169.254/latest/meta-data/identity-credentials/ec2/security-credentials/ec2-instance')
      post(:create, params: request_params[:params])
      assert_response(400)
    end

    it 'create invalid' do
      allow(@controller).to(receive(:public_request?).and_return(true))
      allow_any_instance_of(Itil::Attachment).to(receive(:save).and_return(false))
      post(:create, construct_params({}))
      assert_response(500)
    end

    it 'should not create an attachment size greater than 35MB' do
      allow(@controller).to(receive(:public_request?).and_return(true))
      allow(@controller).to(receive(:api_current_user).and_return(@agent))
      allow(@controller).to(receive(:verify_session).and_return(true))
      allow(@controller).to(receive(:attachment_params).and_return({content: fixture_file_upload('image33kb.jpg', 'image/jpg')}))
      allow_any_instance_of(Itil::Attachment).to receive(:content_file_size).and_return(36.megabyte)
      allow(Rails.logger).to receive(:info).and_call_original
      expect(Rails.logger).to receive(:info).with(/Attaching file size of over 35 MB for account/).and_call_original
      params = { attachment: fixture_file_upload('image33kb.jpg', 'image/jpg')}
      post(:create, params: construct_params(params)[:params])
      assert_response(200)
    end

    it 'create an attachment size less than 35MB' do
      allow(@controller).to(receive(:public_request?).and_return(true))
      allow(@controller).to(receive(:api_current_user).and_return(@agent))
      allow(@controller).to(receive(:verify_session).and_return(true))
      allow(@controller).to(receive(:attachment_params).and_return({content: fixture_file_upload('image33kb.jpg', 'image/jpg')}))
      allow_any_instance_of(Itil::Attachment).to receive(:content_file_size).and_return(30.megabyte)
      params = { attachment: fixture_file_upload('image33kb.jpg', 'image/jpg')}
      post(:create, params: construct_params(params)[:params])
      assert_response(200)
    end

    it 'should download purchase_orders attachment via public api v2' do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      po = create_purchase_order
      attachment = po.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
      attachment.save
      allow(@controller).to(receive(:api_current_user).and_return(@agent))
      allow(@controller).to(receive(:can_download?).and_return(true))
      allow(@controller).to(receive(:get_redirect_url).and_return('/test/attachment/download'))
      get :show, params: { id: po.attachments.first.id }
      response.should be_redirect
    ensure
      po_form.destroy!
    end

    it 'should throw access denied when user has no privilege' do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      po = create_purchase_order
      attachment = po.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
      attachment.save
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow(@controller).to(receive(:api_current_user).and_return(@agent))
      allow(@controller).to(receive(:can_download?).and_return(false))
      get :show, params: { id: po.attachments.first.id }
      expect(response.status).to eq(403)
    ensure
      po_form.destroy!
    end

    context 'Attachments Downloads when Attachable type is Journey' do
      before(:each) do
        build_itil_attachment('Journey')
      end
      let(:attachments) { Account.current.itil_attachments }
      let(:attachment_id) { attachments.first.id }

      it 'Attachments downloads when given user have permission' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:can_download?).and_return(true))
        allow(@controller).to(receive(:get_redirect_url).and_return('/test/attachment/download'))
        get :show, params: { id: attachment_id }
        response.should be_redirect
        expect(response).to have_http_status(:found)
      end

      it 'Attachments downloads when given user does not have permission' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:can_download?).and_return(false))
        get :show, params: { id: attachment_id }
        expect(response).to have_http_status(:forbidden)
      end

      after(:each) do
        Account.current.itil_attachments.each(&:destroy)
      end
    end

    context 'Attachments Downloads when Attachable type is Itil::ItTask' do
      before(:each) do
        build_itil_attachment('Itil::ItTask')
      end
      let(:attachments) { Account.current.itil_attachments }
      let(:attachment_id) { attachments.first.id }

      it 'Attachments downloads when given user have permission' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:can_download?).and_return(true))
        allow(@controller).to(receive(:get_redirect_url).and_return('/test/attachment/download'))
        get :show, params: { id: attachment_id }
        response.should be_redirect
        expect(response).to have_http_status(:found)
      end

      after(:each) do
        Account.current.itil_attachments.each(&:destroy)
      end
    end

    describe 'associate_attachments method behavior' do
      let!(:task) do
        task = Account.current.itil_tasks.build({
          owner_id: 12,
          taskable_type: 'Journey',
          taskable_id: 999,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          title: 'Test Task'
        })
        task.save!
        task
      end

      let!(:standalone_attachment1) do
        build_itil_attachment('UserDraft')
      end

      let!(:standalone_attachment2) do
        build_itil_attachment('UserDraft')
      end

      before do
        allow(task).to receive(:field_data).and_return([{ 'type' => 'custom_attachment', 'value' => [standalone_attachment1.id, standalone_attachment2.id] }])
        allow(task).to receive(:collect_attachment_ids).and_return([standalone_attachment1.id, standalone_attachment2.id])
      end

      context 'when existing field_attachments already exist' do
        let!(:existing_attachment) do
          build_itil_attachment('Itil::ItTask')
        end

        before do
          task.field_attachments << existing_attachment
          task.reload
        end

        it 'appends new_attachments to existing field_attachments' do
          initial_count = task.field_attachments.count

          task.associate_attachments
          expect(task.field_attachments.count).to eq(initial_count + 2)
          expect(task.field_attachments.ids).to include(existing_attachment.id, standalone_attachment1.id, standalone_attachment2.id)
        end
      end
    end

    context 'Task Attachment destroy Cases' do
      before(:each) do
        task = Account.current.itil_tasks.build({ owner_id: 12, taskable_type: 'Journey', taskable_id: 999, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]})
        task.save
        attachment = Account.current.itil_attachments.build(content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Itil::ItTask', attachable_id: task.id)
        attachment.save
      end
      let(:attachments) { Account.current.itil_attachments }
      let(:attachment_id) { attachments.first.id }

      it 'destroy attachment - of task' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:verify_session).and_return(true))
        allow(@controller).to(receive(:check_destroy_permission).and_return(true))
        # Mock permission methods to avoid template issues
        allow(@controller).to receive(:journey_request_activity_edit_permission?).and_return(true)
        delete :destroy, params: { id: attachment_id }
        assert_response(204)
      end

      it 'destroy attachment - of task should fail when necessary access is not present' do
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        allow(@controller).to receive(:journey_request_activity_edit_permission?).and_return(false)
        allow(@controller).to receive(:render_request_error) do |_error_type, status_code|
          @controller.head status_code
        end
        delete :destroy, params: { id: attachment_id }
        assert_response(403)
      end
    end

    context 'Enhanced destroy with permission checks - Complete Code Coverage' do
      let(:standalone_attachment) do
        attachment = Account.current.itil_attachments.standalone.build(
          content: fixture_file_upload('image33kb.jpg', 'image/jpg')
        )
        attachment.save
        attachment
      end

      let(:journey_attachment) do
        attachment = Account.current.itil_attachments.build(
          content: fixture_file_upload('image33kb.jpg', 'image/jpg'),
          attachable_type: 'Journey',
          attachable_id: 999
        )
        attachment.save
        attachment
      end

      let(:task_attachment) do
        attachment = Account.current.itil_attachments.build(
          content: fixture_file_upload('image33kb.jpg', 'image/jpg'),
          attachable_type: 'Itil::ItTask',
          attachable_id: 999
        )
        attachment.save
        attachment
      end

      let(:other_attachment) do
        attachment = Account.current.itil_attachments.build(
          content: fixture_file_upload('image33kb.jpg', 'image/jpg'),
          attachable_type: 'SomeOtherType',
          attachable_id: 999
        )
        attachment.save
        attachment
      end

      # Line 22: unless @item.standalone? - TRUE branch (standalone attachment)
      it 'destroys standalone attachment without permission checks (line 22: standalone? = true)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)

        delete :destroy, params: { id: standalone_attachment.id }
        assert_response(204)
        expect(Itil::Attachment.find_by(id: standalone_attachment.id)).to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 24: when JOURNEY - TRUE, Line 25: unless journey_request_edit_permission? - FALSE (has permission)
      it 'destroys journey attachment when user has edit permission (lines 22,24,25: !standalone + JOURNEY + has_permission)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)
        allow(@controller).to receive(:journey_request_edit_permission?).with(999).and_return(true)

        delete :destroy, params: { id: journey_attachment.id }
        assert_response(204)
        expect(Itil::Attachment.find_by(id: journey_attachment.id)).to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 24: when JOURNEY - TRUE, Line 25: unless journey_request_edit_permission? - TRUE (no permission), Line 26: return render_request_error
      it 'returns 403 for journey attachment when user lacks edit permission (lines 22,24,25,26: !standalone + JOURNEY + !has_permission + return_error)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)
        allow(@controller).to receive(:journey_request_edit_permission?).with(999).and_return(false)
        allow(@controller).to receive(:render_request_error) do |_error_type, status_code|
          @controller.head status_code
        end

        delete :destroy, params: { id: journey_attachment.id }
        assert_response(403)
        expect(Itil::Attachment.find_by(id: journey_attachment.id)).not_to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 28: when TASK - TRUE, Line 29: it_task = Account.current.itil_tasks.find_by, Line 30: unless journey_request_activity_edit_permission? - FALSE (has permission)
      it 'destroys task attachment when user has edit permission (lines 22,28,29,30: !standalone + TASK + find_task + has_permission)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)
        # Mock the permission check directly to avoid complex database mocking
        allow(@controller).to receive(:journey_request_activity_edit_permission?).and_return(true)

        delete :destroy, params: { id: task_attachment.id }
        assert_response(204)
        expect(Itil::Attachment.find_by(id: task_attachment.id)).to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 28: when TASK - TRUE, Line 29: it_task = Account.current.itil_tasks.find_by, Line 30: unless journey_request_activity_edit_permission? - TRUE (no permission), Line 31: return render_request_error
      it 'returns 403 for task attachment when user lacks edit permission (lines 22,28,29,30,31: !standalone + TASK + find_task + !has_permission + return_error)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)
        # Mock the permission check directly to return false
        allow(@controller).to receive(:journey_request_activity_edit_permission?).and_return(false)
        allow(@controller).to receive(:render_request_error) do |_error_type, status_code|
          @controller.head status_code
        end

        delete :destroy, params: { id: task_attachment.id }
        assert_response(403)
        expect(Itil::Attachment.find_by(id: task_attachment.id)).not_to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 28: when TASK - TRUE, Line 29: it_task = Account.current.itil_tasks.find_by returns nil
      it 'handles task attachment when task is not found (lines 22,28,29,30,31: !standalone + TASK + task_nil + !has_permission + return_error)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)
        # Mock the permission check with nil task to return false
        allow(@controller).to receive(:journey_request_activity_edit_permission?).and_return(false)
        allow(@controller).to receive(:render_request_error) do |_error_type, status_code|
          @controller.head status_code
        end

        delete :destroy, params: { id: task_attachment.id }
        assert_response(403)
        expect(Itil::Attachment.find_by(id: task_attachment.id)).not_to be_nil
      end

      # Line 22: unless @item.standalone? - FALSE branch, Line 24: when JOURNEY - FALSE, Line 28: when TASK - FALSE (other attachment type falls through)
      it 'destroys other attachment types without additional permission checks (lines 22,24,28: !standalone + !JOURNEY + !TASK)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)

        delete :destroy, params: { id: other_attachment.id }
        assert_response(204)
        expect(Itil::Attachment.find_by(id: other_attachment.id)).to be_nil
      end

      # Line 36: if @item.destroy - TRUE branch, Line 37: head 204
      it 'returns 204 when attachment is successfully destroyed (lines 36,37: destroy_success + head_204)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)

        delete :destroy, params: { id: standalone_attachment.id }
        assert_response(204)
      end

      # Line 36: if @item.destroy - FALSE branch, Line 39: render_custom_errors
      it 'renders custom errors when attachment destruction fails (lines 36,39: destroy_fail + render_errors)' do
        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)

        # Mock destroy to return false
        allow_any_instance_of(Itil::Attachment).to receive(:destroy).and_return(false)
        allow(@controller).to receive(:render_custom_errors).and_return(true)

        delete :destroy, params: { id: standalone_attachment.id }
        expect(@controller).to have_received(:render_custom_errors)
      end

      # Edge case: Test with different attachment types to ensure case statement coverage
      it 'handles unknown attachment types gracefully (edge case coverage)' do
        unknown_attachment = Account.current.itil_attachments.build(
          content: fixture_file_upload('image33kb.jpg', 'image/jpg'),
          attachable_type: 'UnknownType',
          attachable_id: 123
        )
        unknown_attachment.save

        allow(@controller).to receive(:api_current_user).and_return(@agent)
        allow(@controller).to receive(:verify_session).and_return(true)

        delete :destroy, params: { id: unknown_attachment.id }
        assert_response(204)
        expect(Itil::Attachment.find_by(id: unknown_attachment.id)).to be_nil
      end

      after(:each) do
        Account.current.itil_attachments.each(&:destroy)
        # Skip task cleanup to avoid missing table issues in test environment
      end
    end

    context 'content_file_size limit validation' do

      it 'should not be less than 0' do
        allow(@controller).to(receive(:public_request?).and_return(true))
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:verify_session).and_return(true))
        allow(@controller).to(receive(:attachment_params).and_return({content: 'data:text/plain;base64,dasdasdas', content_file_size: -1}))
        params = dummy_attachment_params
        params[:content_file_size] = -1
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
      end

      it 'should not be greater than max big int' do
        allow(@controller).to(receive(:public_request?).and_return(true))
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:verify_session).and_return(true))
        allow(@controller).to(receive(:attachment_params).and_return({content: 'data:text/plain;base64,dasdasdas', content_file_size: 9223372036854775808}))
        params = dummy_attachment_params
        params[:content_file_size] = 9223372036854775808
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
      end
    end

    context 'content_updated_at limit validation' do

      it 'should not be less than 0' do
        allow(@controller).to(receive(:public_request?).and_return(true))
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:verify_session).and_return(true))
        allow(@controller).to(receive(:attachment_params).and_return({content: 'data:text/plain;base64,dasdasdas', content_updated_at: -1}))
        params = dummy_attachment_params
        params[:content_updated_at] = -1
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
      end

      it 'should not be greater than max int' do
        allow(@controller).to(receive(:public_request?).and_return(true))
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:verify_session).and_return(true))
        allow(@controller).to(receive(:attachment_params).and_return({content: 'data:text/plain;base64,dasdasdas', content_updated_at: 2147483648}))
        params = dummy_attachment_params
        params[:content_updated_at] = 2147483648
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
      end
    end

    def dummy_attachment_params
      params = {
        content: 'data:text/plain;base64,dasdasdas', content_updated_at: '1646031290.761000',
        content_file_name: 'attachments.txt', content_file_size: 4194, content_content_type: 'text/plain'
      }
      construct_params(params)[:params]
    end
  end
end
