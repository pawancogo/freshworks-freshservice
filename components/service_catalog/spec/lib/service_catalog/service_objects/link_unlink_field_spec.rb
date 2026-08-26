# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe ServiceCatalog::ServiceObjects::LinkUnlinkField do
  before do
    @obj = ServiceCatalog::ServiceObjects::LinkUnlinkField.new(init_attr)
  end

  context '#workspace_form_association' do
    it 'should return service_catalog_reference_form' do
      expect(@obj.safe_send(:workspace_form_association)).to eq(:service_catalog_reference_form)
    end
  end

  context '#link_mailer_class' do
    it 'should return ServiceCatalog::FieldLinkMailer' do
      expect(@obj.safe_send(:link_mailer_class)).to eq(ServiceCatalog::FieldLinkMailer)
    end
  end

  context '#get_email_subject' do
    it 'should return success subject' do
      expect(@obj.safe_send(:get_email_subject, true, :link, 1)).to eq(I18n.t('sr_shared_fields.email.link.success.subject', count: 1))
      expect(@obj.safe_send(:get_email_subject, true, :link, 2)).to eq(I18n.t('sr_shared_fields.email.link.success.subject', count: 2))
      expect(@obj.safe_send(:get_email_subject, true, :unlink, 1)).to eq(I18n.t('sr_shared_fields.email.unlink.success.subject', count: 1))
      expect(@obj.safe_send(:get_email_subject, true, :unlink, 2)).to eq(I18n.t('sr_shared_fields.email.unlink.success.subject', count: 2))
    end

    it 'should return failure subject' do
      expect(@obj.safe_send(:get_email_subject, false, :link, 1)).to eq(I18n.t('sr_shared_fields.email.link.failure.subject', count: 1))
      expect(@obj.safe_send(:get_email_subject, false, :link, 2)).to eq(I18n.t('sr_shared_fields.email.link.failure.subject', count: 2))
      expect(@obj.safe_send(:get_email_subject, false, :unlink, 1)).to eq(I18n.t('sr_shared_fields.email.unlink.failure.subject', count: 1))
      expect(@obj.safe_send(:get_email_subject, false, :unlink, 2)).to eq(I18n.t('sr_shared_fields.email.unlink.failure.subject', count: 2))
    end
  end

  context '#get_csv_header' do
    it 'should give csv header' do
      expect(@obj.safe_send(:get_csv_header)).to eq("#{I18n.t('sr_shared_fields.email.link.failure.service_item_header')}, #{I18n.t('sr_shared_fields.email.link.failure.category_header')}, #{I18n.t('sr_shared_fields.email.link.failure.failure_header')}\n")
    end
  end

  context '#generate_failure_reason' do
    it 'should give generic error message when error is not known' do
      field = @account.catalog_items.sample.create_field(type: 1010, label: Faker::Name.name, required: false)
      allow(Catalog::ItemFormField).to receive(:errors).and_return(custom_error_messages)
      expect(@obj.safe_send(:generate_failure_reason, field)).to eq(I18n.t('sr_shared_fields.email.link.failure.linking_failed'))
    end
  end

  def init_attr
    shared_field = @account.workspaces.first.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false)
    { all_form: true, workspace_id: @account.workspaces.first.display_id, field_id: shared_field.id }
  end

  def custom_error_messages
    custom_error = double('error_messages')
    allow(custom_error).to receive(:any?).and_return(false)
    custom_error
  end
end
