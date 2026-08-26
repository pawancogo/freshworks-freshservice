# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::TimeSheetForm, type: :model do

  before do
    current_account.make_current
  end
  describe '#seed' do
    context 'when account is present' do
      context 'and form does not exist' do

        it 'builds and saves the form' do
          allow(current_account).to receive(:time_sheet_form).and_return(nil)
          form_double = current_account.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
          expect(current_account).to receive(:build_time_sheet_form) do |args|
            expect(args[:name]).to eq('Time Sheet Form')
            expect(args[:fields].map { |f| f.slice(:label, :name, :type) }).to eq(
              FormService::TimeSheetFields.get_default_fields.map { |f| f.slice(:label, :name, :type) }
            )
            form_double
          end
          expect(form_double).to receive(:save!)

          described_class.new.seed
        end

        it 'does not call save' do
          expect_any_instance_of(Helpdesk::TimeSheetForm).not_to receive(:save!)
          described_class.new.seed
        end
      end
    end

    context 'when account is nil' do
      it 'does nothing' do
        allow_any_instance_of(described_class).to receive(:current_account).and_return(nil)
        expect_any_instance_of(described_class).not_to receive(:build_time_sheet_form)
        described_class.new.seed
      end
    end

    context 'when save raises error' do
      let(:form) { current_account.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields) }

      before do
        allow(current_account).to receive(:time_sheet_form).and_return(nil)
      end

      it 'notifies NewRelic with error' do
        allow(current_account).to receive(:build_time_sheet_form).and_return(form)
        allow(form).to receive(:save!).and_raise(StandardError.new('save failed'))
        allow(form).to receive(:errors).and_return(double(messages: { base: ['something went wrong'] }))
        expect(NewRelic::Agent).to receive(:notice_error).with(
          an_instance_of(StandardError),
          custom_params: hash_including(
            description: /Error occurred while creating Time Sheet form/,
            form_errors: /something went wrong/
          )
        )
        described_class.new.seed
      end

      it 'notifies NewRelic without form' do
        allow(current_account).to receive(:build_time_sheet_form).and_return(nil)
        allow(nil).to receive(:new_record?).and_raise(StandardError.new('save failed'))
        expect(NewRelic::Agent).to receive(:notice_error).with(
          an_instance_of(StandardError),
          custom_params: hash_including(
            description: /Error occurred while creating Time Sheet form/,
            form_errors: ""
          )
        )
        described_class.new.seed
      end
    end
  end
end
