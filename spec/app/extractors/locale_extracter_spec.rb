# frozen_string_literal: true

require 'spec_helper'

RSpec.describe LocaleExtractor do

  describe '#extract' do

    let(:test_field) { Account.current.ticket_fields.find { |i| i.field_type == 'default_requester' } }
    let(:options) { { i18n_path: 'ticket_fields.form_fields' } }

    context 'when account mode is ITSM' do
      it 'renders strategy specific label' do
        expect(described_class.extract(:label, test_field, {}, options)).to eql('Requester')
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      it 'renders strategy specific label' do
        allow(Current).to receive(:api_translate?).and_return(true)
        expect(described_class.extract(:label, test_field, {}, options)).to eql('Contact')

        allow(Current).to receive(:api_translate?).and_return(false)
        expect(described_class.extract(:label, test_field, {}, options)).to eql('Requester')
      end
    end
  end
end
