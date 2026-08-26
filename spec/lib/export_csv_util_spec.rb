# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ExportCsvUtil do
  let(:dummy_class) do
    Class.new do
      include ExportCsvUtil

      def current_account
        @current_account ||= double('Account')
      end
    end
  end

  subject { dummy_class.new }

  let(:custom_field_visible) { double('Field', label: 'Custom Label', name: 'custom_name', custom: true, visible: true) }
  let(:custom_field_invisible) { double('Field', label: 'Hidden Label', name: 'hidden_name', custom: true, visible: false) }

  before do
    allow(subject).to receive(:current_account).and_return(double('Account',
                                                                  workspace_form_from_cache: double('FormCache',
                                                                                                    active_fields: [custom_field_visible, custom_field_invisible]
                                                                  )
                                                           ))

    allow(I18n).to receive(:t).and_call_original
    allow(I18n).to receive(:t).with('export_data.workspace.id').and_return('ID')
    allow(I18n).to receive(:t).with('export_data.workspace.name').and_return('Name')
    allow(I18n).to receive(:t).with('export_data.workspace.state').and_return('State')
    allow(I18n).to receive(:t).with('export_data.workspace.description').and_return('Description')
    allow(I18n).to receive(:t).with('export_data.workspace.updated_at').and_return('Updated At')
    allow(I18n).to receive(:t).with('export_data.workspace.primary_email_first_name').and_return('First Name')
    allow(I18n).to receive(:t).with('export_data.workspace.primary_email_last_name').and_return('Last Name')
    allow(I18n).to receive(:t).with('export_data.workspace.primary_contact_email').and_return('Email')
    allow(I18n).to receive(:t).with('export_data.workspace.primary_contact_phone').and_return('Phone')
    allow(I18n).to receive(:t).with('export_data.workspace.portal_name').and_return('Portal Name')
    allow(I18n).to receive(:t).with('export_data.workspace.portal_url').and_return('Portal URL')
    allow(I18n).to receive(:t).with('export_data.workspace.email_domains').and_return('Email Domains')
  end

  it 'returns visible custom fields and default fields' do
    result = subject.export_workspace_fields
    expect(result[0]).to eq({ label: 'ID', value: 'id', default_field: true })
    expect(result[1]).to include({ label: 'Name', value: 'name', default_field: true })
    expect(result[2]).to include({ label: 'State', value: 'state', default_field: true })
    expect(result[3]).to include({ label: 'Description', value: 'description', default_field: true })
    expect(result[4]).to include({ label: 'Updated At', value: 'updated_at', default_field: true })
    expect(result[5]).to include({ label: 'First Name', value: 'primary_email_first_name', default_field: true })
    expect(result[6]).to include({ label: 'Last Name', value: 'primary_email_last_name', default_field: true })
    expect(result[7]).to include({ label: 'Email', value: 'primary_contact_email', default_field: true })
    expect(result[8]).to include({ label: 'Phone', value: 'primary_contact_phone', default_field: true })
    expect(result[9]).to include({ label: 'Mapped support portal name', value: 'portal_name', default_field: true })
    expect(result[10]).to include({ label: 'Mapped support portal domain', value: 'portal_url', default_field: true })
    expect(result[11]).to include({ label: 'Email Domains', value: 'email_domains', default_field: true })
  end

  it 'returns visible location fields for msp', account_mode: :msp do
    result = subject.export_location_fields
    expect(result[0][:label]).to eq('Client ID')
    expect(result[1][:label]).to eq('Client Name')
  end

  it 'returns visible location fields for itsm' do
    result = subject.export_location_fields
    expect(result).not_to include(include(name: 'hidden_name'))
  end
end
