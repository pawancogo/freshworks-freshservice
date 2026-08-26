# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::PortalCustomization do
  include PortalVersionsHelpers

  describe '#call' do
    context 'when portal_designer feature is enabled' do
      it 'calls the Versioned class' do
        stub_portal_designer_feature_rspec
        expect(Support::PortalCustomization::Versioned).to receive(:new)
        Support::PortalCustomization.new(params: {}, portal: @account.main_portal).call
      end
    end

    context 'when portal_designer feature is disabled' do
      context 'when user is in try it out mode' do
        it 'calls the Versioned class' do
          stub_try_it_out_rspec
          expect(Support::PortalCustomization::Versioned).to receive(:new)
          Support::PortalCustomization.new(params: {designer: true}, portal: @account.main_portal).call
        end
      end

      context 'when user is not in try it out mode' do
        it 'calls the Default class' do
          allow_any_instance_of(Portal).to receive(:allow_portal_designer_preview?).and_return(false)
          expect(Support::PortalCustomization::Default).to receive(:new)
          Support::PortalCustomization.new(params: {}, portal: @account.main_portal).call
        end
      end
    end
  end
end
