# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeHelperMethods do
  let(:time_helper_object) { Object.new.extend(TimeHelperMethods) }

  describe '#timediff_in_words' do
    it 'returns correct time difference in words' do
      expect(time_helper_object.timediff_in_words(0)).to eq(I18n.t('since_a_second'))
      expect(time_helper_object.timediff_in_words(-10)).to eq(I18n.t('since_a_second'))
      expect(time_helper_object.timediff_in_words(60)).to eq(I18n.t('no_of_minutes', minutes: '1', seconds: '0'))
      expect(time_helper_object.timediff_in_words(120)).to eq(I18n.t('no_of_minutes', minutes: '2', seconds: '0'))
      expect(time_helper_object.timediff_in_words(3600)).to eq(I18n.t('no_of_hours', hours: '1', minutes: '0'))
      expect(time_helper_object.timediff_in_words(86400)).to eq(I18n.t('no_of_days', days: '1', hours: '0'))
      expect(time_helper_object.timediff_in_words(86460)).to eq(I18n.t('no_of_days', days: '1', hours: '0'))
      expect(time_helper_object.timediff_in_words(7265)).to eq(I18n.t('no_of_hours', hours: '2', minutes: '1'))
      expect(time_helper_object.timediff_in_words(5)).to eq(I18n.t('no_of_seconds', seconds: '5'))
    end
  end

  describe '#formatted_time_diff' do
    it 'returns formatted time difference' do
      expect(time_helper_object.formatted_time_diff(0)).to eq("0 second")
      expect(time_helper_object.formatted_time_diff(-10)).to eq("0 second")
      expect(time_helper_object.formatted_time_diff(60)).to eq("1 #{I18n.t('date.minute')} 0 #{I18n.t('date.second')}")
      expect(time_helper_object.formatted_time_diff(120)).to eq("#{I18n.t('date.minutes', number: 2)} 0 #{I18n.t('date.second')}")
      expect(time_helper_object.formatted_time_diff(3600)).to eq("1 #{I18n.t('date.hour')} 0 #{I18n.t('date.minute')} 0 #{I18n.t('date.second')}")
      expect(time_helper_object.formatted_time_diff(7265)).to eq("#{I18n.t('date.hours', number: 2)} 1 #{I18n.t('date.minute')} #{I18n.t('date.seconds', number: 5)}")
      expect(time_helper_object.formatted_time_diff(5)).to eq("#{I18n.t('date.seconds', number: 5)}")
    end
  end
end
