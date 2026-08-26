# frozen_string_literal: true
require 'rails_helper'

describe ContactImportController, type: :controller do
  # Setup mocks and stubs as needed
  let(:account) { double('Account', id: 1, contact_form: double('ContactForm', contact_fields: [], fields: []), users_import: double('UsersImport')) }
  let(:user) { double('User', email: 'test@example.com') }
  let(:current_user) { user }
  let(:current_account) { account }

  before do
    allow(controller).to receive(:current_account).and_return(account)
    allow(controller).to receive(:current_user).and_return(user)
    allow(Current).to receive(:original_user).and_return(nil)
    allow(User).to receive(:current).and_return(user)
  end

  describe '#contact_fields' do
    it 'returns contact fields for original user' do
      allow(Current).to receive(:original_user).and_return(true)
      expect(controller.send(:contact_fields)).to eq(account.contact_form.contact_fields)
    end
    it 'returns editable contact fields for non-original user' do
      allow(Current).to receive(:original_user).and_return(false)
      expect(User).to receive(:current).and_return(user)
      expect(user).to receive(:editable_contact_fields)
      controller.send(:contact_fields)
    end
  end

  describe '#header_fields' do
    it 'returns header fields' do
      allow(controller).to receive(:transform_form_fields).and_return([{ label: 'Test' }])
      expect(controller.send(:header_fields)).to eq(['Test'])
    end
  end

  describe '#import_module' do
    it 'returns contact' do
      expect(controller.send(:import_module)).to eq('contact')
    end
  end

  describe '#import_scoper' do
    it 'returns users_import' do
      expect(controller.send(:import_scoper)).to eq(account.users_import)
    end
  end

  describe '#load_redis_key' do
    it 'returns redis key' do
      stub_const('Redis::RedisKeys::CONTACT_IMPORT', 'contact_import:%{account_id}')
      expect(controller.send(:load_redis_key)).to eq('contact_import:1')
    end
  end

  describe '#transform_form_fields' do
    it 'returns transformed form fields , when account mode is msp', account_mode: :msp do
      allow(controller).to receive(:contact_fields).and_return([double('Field', name: 'email', label: 'Email', required_for_agent: true, editable_in_signup: false)])
      stub_const('ContactImportController::ADDITIONAL_FIELDS', [{ name: 'extn', label: 'Extn', required: false }])
      allow(I18n).to receive(:t).and_return('Primary Email', 'Secondary Emails')
      result = controller.send(:transform_form_fields)
      expect(result).to be_an(Array)
      expect(result.map { |f| f[:name] }).to include('workspace_id', 'email', 'secondary_emails', 'extn')
    end

    it 'returns transformed form fields' do
      allow(controller).to receive(:contact_fields).and_return([double('Field', name: 'email', label: 'Email', required_for_agent: true, editable_in_signup: false)])
      stub_const('ContactImportController::ADDITIONAL_FIELDS', [{ name: 'extn', label: 'Extn', required: false }])
      allow(I18n).to receive(:t).and_return('Primary Email', 'Secondary Emails')
      result = controller.send(:transform_form_fields)
      expect(result).to be_an(Array)
      expect(result.map { |f| f[:name] }).to include('email', 'secondary_emails', 'extn')
    end

    it 'does not add secondary_emails if field is not email' do
      allow(WorkspaceStrategies::Helpers::Contact).to receive(:fetch).with('import_fields').and_return([])
      allow(controller).to receive(:contact_fields).and_return([double('Field', name: 'not_email', label: 'Not Email', required_for_agent: false, editable_in_signup: false)])
      stub_const('ContactImportController::ADDITIONAL_FIELDS', [{ name: 'extn', label: 'Extn', required: false }])
      allow(I18n).to receive(:t).and_return('Not Email')
      result = controller.send(:transform_form_fields)
      expect(result.map { |f| f[:name] }).to include('not_email', 'extn')
      expect(result.map { |f| f[:name] }).not_to include('secondary_emails')
    end
  end

  describe '#build_import_params' do
    it 'builds import params' do
      controller.instance_variable_set(:@file_name, 'file.csv')
      controller.instance_variable_set(:@file_location, '/tmp/file.csv')
      controller.instance_variable_set(:@field_params, [['email', 0]])
      allow(controller).to receive(:load_redis_key).and_return('redis_key')
      expect(controller.send(:build_import_params)).to eq({
        account_id: 1,
        email: 'test@example.com',
        type: 'contact',
        redis_key: 'redis_key',
        customers: {
          file_name: 'file.csv',
          file_location: '/tmp/file.csv',
          fields: [['email', 0]]
        }
      })
    end
  end

  describe '#save_new_import' do
    it 'calls create_users_import' do
      expect(account).to receive(:create_users_import).with({ source: anything })
      controller.send(:save_new_import)
    end
  end

  describe '#worker_job_class' do
    it 'returns Import::Contact' do
      stub_const('Import::Contact', Class.new)
      expect(controller.send(:worker_job_class)).to eq(Import::Contact)
    end
  end

  describe 'Import::Contact#perform' do
    it 'call import_worker based on account mode and raise error if args not given', account_mode: :msp do
      expect { Import::Contact.new.perform({}) }.to raise_error(NoMethodError)
    end

    it 'call import_worker based on account mode and raise error if args not given' do
      expect { Import::Contact.new.perform({}) }.to raise_error(NoMethodError)
    end
  end

  describe 'Import::Customers::Base#update_redis_key' do
    it 'call update_redis_key and return if redis key is blank' do
      result = Import::Customers::Base.new({email: User.first.email, type: 'contact', customers: {first_name: 'test'}}).send(:update_redis_key)
      expect(result).to be_nil
    end

    it 'call update_redis_key and does not return if redis key is not blank' do
      base = Import::Customers::Base.new({email: User.first.email, type: 'contact', redis_key: 'CONTACT_IMPORT', customers: {first_name: 'test'}})
      base.instance_variable_set(:@rows, [])
      result = base.send(:update_redis_key)
      expect(result).to be_a(Numeric)
    end
  end
end
