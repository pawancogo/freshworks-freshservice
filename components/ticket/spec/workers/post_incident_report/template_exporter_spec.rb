# frozen_string_literal: true
require 'spec_helper'

RSpec.describe PostIncidentReport::TemplateExporter, type: :model do

  before(:each) do
    Portal.reset_current
    @account.make_current
    @agent.make_current

    Sidekiq::Worker.clear_all
    @account.data_exports.where(source: DataExport::EXPORT_TYPE[:pir_template]).each(&:destroy)
  end

  let(:export_params) do
    {
      exporter_type: 'pir_template',
      export_type: 'pir_template',
      format: Ticket::PostIncidentReport::Constants::ALLOWED_TEMPLATE_EXPORT_FORMAT.first,
      export_object_id: Faker::Number.number(digits: 4),
      account_id: @account.id,
      current_user_id: @agent.id,
      host: @account.full_domain,
      user_id: @agent.id,
    }
  end

  subject(:exporter) { described_class.new(export_params) }

  describe '#initialize' do
    it 'sets instance variables correctly' do
      expect(subject.instance_variable_get(:@no_export_data)).to be_falsey
      expect(subject.instance_variable_get(:@export_params)).to eq(export_params)
    end
  end

  it 'should send export data email with proper params' do
    expect(DataExportMailer).to receive(:pir_template_export).with(hash_including({
      user: instance_of(@agent.class),
      domain: @account.full_domain,
      export_type: 'pir_template',
      account: instance_of(@account.class),
      template: nil
    })).once

    described_class.new(export_params).export
  end
end
