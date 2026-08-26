# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe ReferenceForm::FieldValidation, type: :unit do
  def base_attachment_create_params(allowed_file_types: %w[.jpg])
    {
      field_type: 'custom_attachment',
      label: Faker::Lorem.words(number: 2).join(' '),
      position: 1,
      required: false,
      field_options: {
        visible_in_portal: true,
        visible_in_agent_portal: true,
        displayed_to_requester: true,
        requester_can_edit: true,
        visible_in_public: true,
        required_for_create: false,
        required_for_closure: false,
        pdf: true,
        max_attachment_limit: 4,
        allowed_file_types: allowed_file_types
      }
    }
  end

  before do
    @account = Account.current || create(:account)
    @account.make_current
    @account.features.formula_attachment_fields.create
    @account.enable_itsm_sr_new_fields!
    @account.enable_support_v2
    allow(Current).to receive(:private_api?).and_return(true)
  end

  after do
    @account.features.formula_attachment_fields.destroy
    @account.clear_itsm_sr_new_fields!
    @account.disable_support_v2
  end

  describe 'custom_attachment allowed_file_types vs global whitelist' do
    context 'when Account#whitelisted_attachment_extensions? is true' do
      before do
        allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
        allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(%w[.jpg .pdf])
      end

      it 'adds field_options error when allowed_file_types are not on the global whitelist' do
        v = described_class.new(base_attachment_create_params(allowed_file_types: %w[.exe]), { action: :create })
        expect(v).not_to be_valid
        expect(v.errors[:field_options].to_s.downcase).to include('exe')
      end

      it 'does not add whitelist errors when allowed_file_types are on the whitelist' do
        v = described_class.new(base_attachment_create_params(allowed_file_types: %w[.jpg]), { action: :create })
        expect(v).to be_valid
      end

      it 'adds field_options error on update when allowed_file_types are not on the global whitelist' do
        parent_form = double('parent_form', flat_fields: [])
        attachment_field = instance_double(
          Catalog::ItemFormField,
          service_field_type: :custom_attachment,
          field_type: 'custom_attachment',
          type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          content_field?: false,
          id: 1,
          label_value: 'attachment_label',
          _parent_form: parent_form
        )
        update_params = base_attachment_create_params.except(:field_type).merge(
          field_options: base_attachment_create_params[:field_options].merge(allowed_file_types: %w[.bat])
        )
        v = described_class.new(update_params, { action: :update }, attachment_field)
        expect(v).not_to be_valid
        expect(v.errors[:field_options].to_s.downcase).to include('bat')
      end
    end

    context 'when Account#whitelisted_attachment_extensions? is false' do
      before do
        allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(false)
      end

      it 'does not reject extensions that are absent from the whitelist config' do
        v = described_class.new(base_attachment_create_params(allowed_file_types: %w[.exe]), { action: :create })
        expect(v).to be_valid
      end
    end
  end
end
