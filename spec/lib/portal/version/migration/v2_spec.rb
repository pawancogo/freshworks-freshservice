# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::Migration::V2 do
  include PortalVersionsHelpers

  describe '#call' do

    context 'when user migrate v2 to portal_designer' do
      context 'when no customization done' do
        it 'returns true' do
          stub_support_v2_rspec
          allow_any_instance_of(Portal::Version).to receive(:draft!).and_return(true)
          @agent.make_current
          expect(Portal::Version::Migration::V2.new(portal: @account.main_portal).call).to eq(true)
        end
      end

      context 'when customization done to portal_home' do
        it 'returns true' do
          stub_support_v2_rspec
          allow_any_instance_of(Portal::Version).to receive(:draft!).and_return(true)
          portal_template = @account.main_portal.template
          portal_template.pages.new(page_type: Portal::Page.page_key_by_token[:portal_home], content: '<dummy></dummy>')
          portal_template.pages.new(page_type: Portal::Page.page_key_by_token[:submit_ticket], content: '<dummy></dummy>')
          portal_template.save!
          @agent.make_current
          expect(Portal::Version::Migration::V2.new(portal: @account.main_portal).call).to eq(true)
        end
      end
    end
  end

end
