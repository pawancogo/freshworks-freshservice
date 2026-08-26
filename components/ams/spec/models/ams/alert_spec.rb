# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::Alert do
  describe '#to liquid' do
    it 'creates Alert drop' do
      alert_drop = described_class.new(sample_alert).to_liquid
      expect(alert_drop).to be_an_instance_of Ams::AlertDrop
    end
  end

  describe '#new' do
    it 'converts alert hash to PORO and additional_info is json' do
      alert = sample_alert
      primary_alert = described_class.new(alert)
      alert_attributes_for_wf.each do |field|
        next if %w(acknowledged_by).include? field

        expect(primary_alert.send(field)).to be_eql(alert[field])
      end
      expect(primary_alert.acknowledged).to be_eql(true)
      expect(primary_alert.acknowledged_by_id).to be_eql(alert['acknowledged_by'])
    end
  end
end
