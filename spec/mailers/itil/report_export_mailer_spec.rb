# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Itil::ReportExportMailer do

  before_all do
    @user = User.first.make_current
    @c_report = Itil::CustomReport.new(name: Faker::Lorem.word, description: Faker::Lorem.sentence, user_id: @user.id, account_id: Account.current.id)
    @options = {
      user: @user, url: 'http://localhost.freshgenie.com/', email: 'sample@freshservice.com', destination_type: 'others', c_report: @c_report, recipients: Faker::Internet.email,
      description: @c_report.description, file_path: '/path/to/dummy_file.xls', file_format: 'xls'
    }
  end

  it 'should send report export email, with basic headers - regular report with file_path' do
    allow(File).to receive(:read).with(@options[:file_path], { mode: 'rb' }).and_return(Faker::Lorem.sentences.join)
    message = Itil::ReportExportMailer.new.report_export(@options)
    assert_equal(message.class, Mail::Message)
    assert_equal(message.to.first, @options[:recipients] )
    assert_equal(message.From.value, Account.current.default_friendly_email)
    assert_equal(message.subject, "#{@user.name} has sent you a Freshservice report : #{@c_report.name}.")
    assert_equal(message.filename, @options[:file_path].split('/').last)
  end

  it 'should send report export email, with basic headers - scheduled report with file_path' do
    allow(File).to receive(:read).with(@options[:file_path], { mode: 'rb' }).and_return(Faker::Lorem.sentences.join)
    option = @options.merge({scheduled_report: true, subject: Faker::Lorem.sentence})
    message = Itil::ReportExportMailer.new.report_export(option)
    assert_equal(message.class, Mail::Message)
    assert_equal(message.to.first, @options[:recipients] )
    assert_equal(message.From.value, Account.current.default_friendly_email)
    assert_equal(message.subject, option[:subject])
    assert_equal(message.filename, @options[:file_path].split('/').last)
  end

  it 'should send report export email, with basic headers - regular report with export_url' do
    allow(File).to receive(:read).with(@options[:file_path], { mode: 'rb' }).and_return(Faker::Lorem.sentences.join)
    option = @options.merge(export_url: 'example.com/test-url/file')
    option.except!(:file_path, :file_format)
    message = Itil::ReportExportMailer.new.report_export(option)
    assert_equal(message.class, Mail::Message)
    assert_equal(message.to.first, @options[:recipients] )
    assert_equal(message.From.value, Account.current.default_friendly_email)
    assert_equal(message.subject, "#{@user.name} has sent you a Freshservice report : #{@c_report.name}.")
    assert_equal(message.filename, nil)

  end

  it 'should send no_report_export data email' do
    message = Itil::ReportExportMailer.new.no_report_data(@options)
    assert_equal(message.class, Mail::Message)
    assert_equal(message.to.first, @options[:recipients] )
    assert_equal(message.From.value, Account.current.default_friendly_email)
    assert_equal(message.subject, "No data for your report - #{@c_report.name}")
    assert_equal(message.filename, nil)
  end
end
