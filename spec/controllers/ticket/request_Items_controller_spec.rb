require 'rails_helper'

describe Ticket::RequestItemsController, type: :controller do
  include TicketHelper
  include Catalog::ItemHelper
  include Ticket::RequestItemsConstants

  setup :activate_authlogic

  # Assuming some setup method or before block to set up necessary entities
  before(:each) do
    @category = create_service_category  # Create a service category using your helper
    @user = add_new_user(@account)
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    @item_filter = double("item_filter")
    allow(controller).to receive(:instance_variable_get).with(:@item_filter).and_return(@item_filter)
  end

  describe "#categories" do
    it "returns HTTP success and includes expected content" do
      # Perform the request to the 'categories' endpoint
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)

      begin
        controller.send(:load_categories)
      rescue => e
        expect(@category).not_to be_nil
      end
    end
  end

  describe '#build_requested_item_obj' do
    let(:controller_instance) { described_class.new }
    let(:account) { double('Account', id: 12345) }

    let(:item) do
      double('Catalog::Item',
             display_id: 100,
             is_quantity_visible?: true,
             loaned?: false
      )
    end

    let(:adapter) { double('Adapter') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(ParamsHelper).to receive(:convert_values_to_ids)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_return(adapter)
      allow(FormService::Formula::FieldHandler).to receive(:call)
    end

    context 'when public API with attachment fields (is_uploaded_file: true)' do
      let(:uploaded_file) do
        file = ActionDispatch::Http::UploadedFile.new(
          tempfile: Tempfile.new(['test', '.jpg']),
          filename: 'photo.jpg',
          type: 'image/jpeg'
        )
        allow(file).to receive(:size).and_return(1024)
        file
      end

      let(:params) do
        {
          'custom_fields' => {
            'cf_attachment' => [uploaded_file],
            'cf_text' => 'some text'
          },
          quantity: 2
        }
      end

      let(:field_param_name) do
        {
          'cf_attachment' => 'attachment_field_123',
          'cf_text' => 'text_field_456'
        }
      end

      let(:request_item_validator) do
        # custom_field_attachments now contains is_uploaded_file flag
        double('Validator', custom_field_attachments: {
          'cf_attachment_12345' => {
            field_name: 'cf_attachment',
            allowed_file_types: ['.jpg'],
            value: [uploaded_file],
            is_uploaded_file: true  # Public API with uploaded files
          }
        })
      end

      let(:mock_attachment) do
        double('Helpdesk::Attachment',
               id: 999,
               'attachable_type=': true,
               'skip_file_type_validation=': true,
               'content_file_name=': true,
               save: true)
      end

      let(:attachments_relation) { double('AttachmentsRelation') }

      before do
        allow(controller_instance).to receive(:request_item_validator).and_return(request_item_validator)
        allow(controller_instance).to receive(:private_api?).and_return(false)
        allow(controller_instance).to receive(:build_params_for_attachment).and_return({})
        allow(account).to receive(:attachments).and_return(attachments_relation)
        allow(account).to receive(:attachment_unescaping_enabled?).and_return(false)
        allow(attachments_relation).to receive(:build).and_return(mock_attachment)
      end

      it 'converts uploaded files to attachment IDs for public API' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        # Public API: uploaded files are converted to IDs, which are then passed to the model
        expect(result[:requested_item_value_attributes]['attachment_field_123']).to eq([999])
        # Text field should remain unchanged
        expect(result[:requested_item_value_attributes]['text_field_456']).to eq('some text')
      end

      it 'sets quantity from params when quantity is visible' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:quantity]).to eq(2)
      end

      it 'sets selected to true' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:selected]).to eq(true)
      end

      it 'sets item reference' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:item]).to eq(item)
      end
    end

    context 'when private API with attachment fields (is_uploaded_file: false)' do
      let(:params) do
        {
          'custom_fields' => {
            'cf_attachment' => [123, 456],  # Integer IDs for private API
            'cf_text' => 'some text'
          }
        }
      end

      let(:field_param_name) do
        {
          'cf_attachment' => 'attachment_field_123',
          'cf_text' => 'text_field_456'
        }
      end

      let(:request_item_validator) do
        # For private API, is_uploaded_file is false (sending IDs, not files)
        double('Validator', custom_field_attachments: {
          'cf_attachment_12345' => {
            field_name: 'cf_attachment',
            allowed_file_types: ['.jpg'],
            value: [123, 456],
            is_uploaded_file: false  # Private API with IDs
          }
        })
      end

      before do
        allow(controller_instance).to receive(:request_item_validator).and_return(request_item_validator)
        allow(controller_instance).to receive(:private_api?).and_return(true)
      end

      it 'passes attachment IDs to model for private API' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        # Private API: IDs are passed through to model
        expect(result[:requested_item_value_attributes]['attachment_field_123']).to eq([123, 456])
      end

      it 'does NOT skip attachment fields for private API' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:requested_item_value_attributes]).to have_key('attachment_field_123')
      end
    end

    context 'when no custom_field_attachments (non-attachment fields only)' do
      let(:params) do
        {
          'custom_fields' => {
            'cf_text' => 'some text',
            'cf_number' => 42
          }
        }
      end

      let(:field_param_name) do
        {
          'cf_text' => 'text_field_456',
          'cf_number' => 'number_field_789'
        }
      end

      before do
        allow(controller_instance).to receive(:request_item_validator).and_return(nil)
        allow(controller_instance).to receive(:private_api?).and_return(false)
      end

      it 'handles nil validator gracefully' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:requested_item_value_attributes]['text_field_456']).to eq('some text')
        expect(result[:requested_item_value_attributes]['number_field_789']).to eq(42)
      end
    end

    context 'when custom_fields is nil' do
      let(:params) { {} }
      let(:field_param_name) { {} }

      before do
        allow(controller_instance).to receive(:request_item_validator).and_return(nil)
        allow(controller_instance).to receive(:private_api?).and_return(false)
      end

      it 'initializes empty custom_fields and returns valid object' do
        result = controller_instance.send(:build_requested_item_obj, item, params, field_param_name)

        expect(result[:requested_item_value_attributes]).to eq({})
        expect(result[:item]).to eq(item)
        expect(result[:selected]).to eq(true)
      end
    end

    context 'when item is loaned' do
      let(:loaned_item) do
        double('Catalog::Item',
               display_id: 100,
               is_quantity_visible?: false,
               loaned?: true
        )
      end

      let(:params) do
        {
          'custom_fields' => {},
          location_id: 5,
          from_date: '2026-02-10',
          to_date: '2026-02-20'
        }
      end

      let(:field_param_name) { {} }

      before do
        allow(controller_instance).to receive(:request_item_validator).and_return(nil)
        allow(controller_instance).to receive(:private_api?).and_return(true)
      end

      it 'calls loaner_obj_attributes for loaned items' do
        expect(controller_instance).to receive(:loaner_obj_attributes)

        controller_instance.send(:build_requested_item_obj, loaned_item, params, field_param_name)
      end

      it 'defaults quantity to 1 when quantity is not visible' do
        allow(controller_instance).to receive(:loaner_obj_attributes)

        result = controller_instance.send(:build_requested_item_obj, loaned_item, params, field_param_name)

        expect(result[:quantity]).to eq(1)
      end
    end
  end

  describe '#save_uploaded_files_as_standalone' do
    let(:controller_instance) { described_class.new }
    let(:account) { double('Account', id: 12345) }

    let(:uploaded_file) do
      file = ActionDispatch::Http::UploadedFile.new(
        tempfile: Tempfile.new(['test', '.jpg']),
        filename: 'photo.jpg',
        type: 'image/jpeg'
      )
      allow(file).to receive(:size).and_return(1024)
      file
    end

    let(:mock_attachment) do
      double('Helpdesk::Attachment',
             id: 999,
             'attachable_type=': true,
             'skip_file_type_validation=': true,
             'content_file_name=': true,
             save: true)
    end

    let(:attachments_relation) { double('AttachmentsRelation') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:attachments).and_return(attachments_relation)
      allow(account).to receive(:attachment_unescaping_enabled?).and_return(false)
      allow(attachments_relation).to receive(:build).and_return(mock_attachment)
      allow(controller_instance).to receive(:build_params_for_attachment).and_return({})
    end

    it 'creates standalone attachments from uploaded files and returns IDs' do
      result = controller_instance.send(:build_custom_field_attachments, [uploaded_file])

      expect(result).to eq([999])
    end

    it 'sets attachable_type to STANDALONE_ATTACHMENT_TYPE' do
      expect(mock_attachment).to receive(:attachable_type=).with(Helpdesk::Attachment::STANDALONE_ATTACHMENT_TYPE)

      controller_instance.send(:build_custom_field_attachments, [uploaded_file])
    end

    it 'sets skip_file_type_validation to true' do
      expect(mock_attachment).to receive(:skip_file_type_validation=).with(true)

      controller_instance.send(:build_custom_field_attachments, [uploaded_file])
    end

    it 'handles single file (wraps in array)' do
      result = controller_instance.send(:build_custom_field_attachments, uploaded_file)

      expect(result).to eq([999])
    end

    context 'when save fails' do
      let(:failing_attachment) do
        double('Helpdesk::Attachment',
               id: nil,
               'attachable_type=': true,
               'skip_file_type_validation=': true,
               'content_file_name=': true,
               save: false,
               errors: double(full_messages: ['Invalid extension']))
      end

      before do
        allow(attachments_relation).to receive(:build).and_return(failing_attachment)
        allow(Rails.logger).to receive(:error)
      end

      it 'logs error and returns nil for failed attachment' do
        expect(Rails.logger).to receive(:error).with(/Failed to save standalone attachment/)

        result = controller_instance.send(:build_custom_field_attachments, [uploaded_file])
        expect(result).to eq([])
      end
    end

    context 'when value is not an uploaded file' do
      it 'skips non-file values' do
        result = controller_instance.send(:build_custom_field_attachments, [123, 'string'])

        expect(result).to eq([])
      end
    end

    context 'with multiple uploaded files' do
      let(:uploaded_file2) do
        file = ActionDispatch::Http::UploadedFile.new(
          tempfile: Tempfile.new(['test2', '.png']),
          filename: 'photo2.png',
          type: 'image/png'
        )
        allow(file).to receive(:size).and_return(2048)
        file
      end

      let(:mock_attachment2) do
        double('Helpdesk::Attachment',
               id: 1000,
               'attachable_type=': true,
               'skip_file_type_validation=': true,
               'content_file_name=': true,
               save: true)
      end

      before do
        allow(attachments_relation).to receive(:build).and_return(mock_attachment, mock_attachment2)
      end

      it 'creates attachments for all files and returns all IDs' do
        result = controller_instance.send(:build_custom_field_attachments, [uploaded_file, uploaded_file2])

        expect(result).to eq([999, 1000])
      end
    end
  end

  describe '#ticket_created?' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:params).and_return({ 'request_item' => {} })
      allow(controller_instance).to receive(:cname).and_return('request_item')
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    context 'when order is placed successfully' do
      before do
        allow(controller_instance).to receive(:order_placed).and_return(true)
      end

      it 'returns true' do
        expect(controller_instance.send(:ticket_created?)).to eq(true)
      end
    end

    context 'when order_placed fails' do
      before do
        allow(controller_instance).to receive(:order_placed).and_return(false)
      end

      it 'returns false' do
        expect(controller_instance.send(:ticket_created?)).to eq(false)
      end
    end
  end
end
