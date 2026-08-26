# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::PortalFeatures, type: :unit do
  describe '.list' do
    before { @account.make_current }

    shared_examples 'major_incident on portal feature list' do |expected_in_list|
      it((expected_in_list ? 'includes :major_incident' : 'does not include :major_incident')) do
        list = described_class.list
        if expected_in_list
          expect(list).to include(:major_incident)
        else
          expect(list).not_to include(:major_incident)
        end
      end
    end

    context 'with stubbed Account#features_included?' do
      before do
        allow(Account.current).to receive(:features_included?).and_wrap_original do |method, feature|
          if feature == :major_incident
            major_incident_enabled
          else
            method.call(feature)
          end
        end
      end

      context 'when features_included?(:major_incident) is true' do
        let(:major_incident_enabled) { true }

        include_examples 'major_incident on portal feature list', true
      end

      context 'when features_included?(:major_incident) is false' do
        let(:major_incident_enabled) { false }

        include_examples 'major_incident on portal feature list', false
      end
    end
  end
end
