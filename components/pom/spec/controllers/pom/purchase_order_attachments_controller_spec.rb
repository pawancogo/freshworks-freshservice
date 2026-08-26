require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrderAttachmentsController, type: :controller, v2_controller: true do
    include WorkspacesHelper

    routes { Pom::Engine.routes }
    before do
      setup
      @account.add_features(["purchase_order"])
      @po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      @po_form.save!
    end
    def request_params
      { :version => "v2", :format => :json }
    end
    it('index') do
      po = create_purchase_order
      create_purchase_order_attachment(1, po.id, "test.pdf")
      get(:index, controller_params(:purchase_order_id => po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_order_attachments"]["attachments"].length).to(eq(1))
    end
    it("index with no attachment") do
      po = create_purchase_order
      get(:index, controller_params(:purchase_order_id => po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_order_attachments"]["attachments"].length).to(eq(0))
    end
    it('destroy') do
      po = create_purchase_order
      attachment = create_purchase_order_attachment(1, po.id, "test.pdf")
      delete(:destroy, controller_params(:purchase_order_id => po.display_id, :id => attachment.id))
      assert_response(204)
    end
    it("destroy with invalid id") do
      po = create_purchase_order
      delete(:destroy, controller_params(:purchase_order_id => po.display_id, :id => 10000))
      assert_response(404)
    end
    it('should not create attachment with SSRF content') do
      content = 'https://169.254.169.254/latest/meta-data/identity-credentials/ec2/security-credentials/ec2-instance'
      po_id = create_purchase_order.display_id
      params = { purchase_order_id: po_id, content: content, content_file_name: 'Test.pdf' }
      post(:create, construct_params(params))
      assert_response(400)
    end

    describe 'workspace privilege validation' do
      before(:each) do
        secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
        Workspace.primary_workspace.make_current
        @po = create_purchase_order(Faker.name, { workspace_id: secondary_workspace.display_id })
      end

      context 'when agent without necessary privilege on a workspace tries to get attachments of a purchase order from that workspace' do
        it('should return 403 and not allow the agent to get') do
          create_purchase_order_attachment(@account.id, @po.id, 'test.pdf')

          get(:index, params: controller_params(purchase_order_id: @po.display_id)[:params])

          assert_response(403)
        end
      end

      context 'when agent without necessary privilege on a workspace tries to create attachments in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to create') do
          content = 'data:application/pdf;base64,JVBERi0xLjQKJeLjz9MKNSAwIG9i'
          params = { purchase_order_id: @po.display_id, content: content, content_file_name: 'Test.pdf' }

          post(:create, params: construct_params(params)[:params])

          assert_response(403)
        end
      end

      context 'when agent without necessary privilege on a workspace tries to delete attachments in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to delete') do
          attachment = create_purchase_order_attachment(@account.id, @po.id, 'test.pdf')

          delete(:destroy, params: controller_params(purchase_order_id: @po.display_id, id: attachment.id)[:params])

          assert_response(403)
        end
      end
    end

    after do
      PurchaseOrder.destroy_all
      Itil::Attachment.destroy_all
      @po_form.destroy
    end
  end
end
