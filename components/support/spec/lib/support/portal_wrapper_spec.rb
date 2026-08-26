# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::PortalWrapper do

  context 'when portal_designer feature is enabled' do
    context 'when portal is in draft state'do
      it 'should get the data from current version draft' do
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
        allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
        allow_any_instance_of(Portal).to receive(:preview?).and_return(true)
        @agent.make_current
        draft_data = Faker::Lorem.characters(number: 25)
        @account.main_portal.versions.new({content: {portal: {name: draft_data}}}).draft!
        portal_info = Support::PortalWrapper.new(portal: Account.current.main_portal)
        expect(portal_info.portal_name).to eq(draft_data)
        @account.main_portal.versions.new.discard_draft
      end
    end

    context 'when required field is not portal content draft' do
      it 'should get the data from drop' do
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
        allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
        portal_info = Support::PortalWrapper.new(portal: Account.current.main_portal)
        expect(portal_info.home_url).to eq(Rails.application.routes.url_helpers.support_home_path)
      end
    end
  end

  context 'when portal_designer feature is disabled' do
    context 'when portal is not in draft state' do
      it 'should get the data from drop' do
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
        allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
        portal_info = Support::PortalWrapper.new(portal: Account.current.main_portal)
        expect(portal_info.contact_info).to eq(@account.main_portal.contact_info)
      end
    end
  end
end
