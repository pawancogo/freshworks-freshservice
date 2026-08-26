# frozen_string_literal: true
require 'spec_helper'

describe SubscriptionAdmin::Imports::ValidateCsvController do
  include Import::Csv::FileUtil
  setup :activate_authlogic

  before(:each) do
    @request.host = "#{AppConfig[:admin_subdomain]}.#{AppConfig[:base_domain][Rails.env]}"
    @request.env['HTTPS'] = 'on'
    login_admin_user
    @account = Account.last.make_current
    @account.reload
    allow_any_instance_of(AdminUser).to receive(:has_role?).and_return(true)
    @csv_file_object = fixture_file_upload('agents_import/agent.csv', 'csv')
    @non_csv_file_object = fixture_file_upload('freshid/user.json', 'json')
    @large_csv = fixture_file_upload('csv_validation/validation_check.csv', 'csv')
    @args = {'source' => 'csv', 'controller' => 'subscription_admin/imports/validate_csv', 'action' => 'validate_csv', 'csv' => {'fs_domain' => @account.full_domain}}
  end

  after(:each) do
    Account.reset_current
  end

  describe '#csv_validation' do
    it 'should validate the CSV' do
      @args['csv']['file'] = @csv_file_object
      post :validate_csv, params: @args
      expect(response.code&.to_i).to be_eql 200
      expect(response.body.include?('Please correct the CSV and revalidate before the import')).to be true
    end
    it 'saves the CSV' do
      att = @account.attachments.create(content: @csv_file_object, description: 'test csv file')
      csv_file = save_csv(@account, att)
      result = csv_file.starts_with?('/tmp/import/files')
      expect(result).to be true
    end
    it 'should throw error for non-CSV file' do
      @args['csv']['file'] = @non_csv_file_object
      post :validate_csv, params: @args
      expect(response.code&.to_i).to be_eql 302
      expect(flash['error']).to be_eql 'File should be in CSV format'
    end
    it 'should not display first N-100 rows if N>100 rows in CSV' do
      @args['csv']['file'] = @large_csv
      post :validate_csv, params: @args
      expect(response.code&.to_i).to be_eql 200
      result = response.body.include?('Test record') # 1st row in @large_csv
      expect(result).to be false
    end
    it 'should send report' do
      args = {
        email: User.first.email,
        name: 'abishek'
      }
      Import::ValidateWorker.new(args).perform
    end
    it 'should handle exception' do
      args = {
        email: User.first.email,
        name: 'abishek'
      }
      allow(CSVBridge).to receive(:open).and_raise(StandardError)
      Import::ValidateWorker.new(args).perform
    end
  end
end
