# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::Publish do
  include PortalVersionsHelpers

  describe '#call' do

    context 'when portal_designer feature is enabled' do
      context 'when portal has draft version' do
        it 'returns true' do
          stub_portal_designer_feature_rspec
          create_draft_with_dummy_params(@agent)
          expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
          discard_draft(@agent)
        end
      end

      context 'when portal does not have any draft version' do
        it 'returns false' do
          stub_portal_designer_feature_rspec
          @agent.make_current
          expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(false)
        end
      end

    end

    context 'when user is in try_it_out mode' do
      context 'when portal has draft version' do
        it 'returns true' do
          stub_try_it_out_rspec
          create_draft_with_dummy_params(@agent)
          expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
          discard_draft(@agent)
        end
      end

      context 'when portal does not have any draft version' do
        it 'returns false' do
          @agent.make_current
          expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(false)
        end
      end

      context 'when v1 main_portal is published' do
        context 'when child_portal does not have draft version' do
          it 'migrate child portals to portal_designer with default version' do
            allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
            stub_disable_support_v2_rspec
            stub_try_it_out_rspec
            child_portal = create_child_portal
            create_draft_with_dummy_params(@agent)
            @agent.make_current
            expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
            expect(child_portal.send(:portal_designer_key_set?)).to eq('true')
            discard_draft(@agent)
            destroy_child_portal(child_portal.id)
          end
        end

        context 'when child_portal has draft version' do
          it 'migrate child portals to portal_designer with draft version' do
            allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
            child_portal = create_child_portal
            stub_disable_support_v2_rspec
            stub_try_it_out_rspec
            create_draft_with_dummy_params(@agent)
            version = Portal::Version.default_version(child_portal)
            version.draft!
            @agent.make_current
            expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
            expect(child_portal.send(:portal_designer_key_set?)).to eq('true')
            discard_draft(@agent)
            destroy_child_portal(child_portal.id)
          end
        end

        context 'when child_portal publish throws exception' do
          it 'logs the error while migrating child_portal' do
            allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
            child_portal = create_child_portal
            stub_disable_support_v2_rspec
            stub_try_it_out_rspec
            create_draft_with_dummy_params(@agent)
            version = Portal::Version.default_version(child_portal)
            version.draft!
            @agent.make_current
            allow_any_instance_of(Portal::Version::Publish).to receive(:publish_draft).and_raise('Exception')
            allow(Rails.logger).to receive(:error)
            expect(Rails.logger).to receive(:error).with(/Error while migrating child portal/).at_least(:once)
            expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
            discard_draft(@agent)
            destroy_child_portal(child_portal.id)
          end
        end
      end

      context 'when v2 main_portal is published' do
        it 'does not migrate child portal to portal_designer' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          stub_disable_portal_designer_rspec
          child_portal = create_child_portal
          stub_support_v2_rspec
          stub_try_it_out_rspec
          create_draft_with_dummy_params(@agent)
          expect(Portal::Version::Publish.new(params: {}, portal: @account.main_portal).call).to eq(true)
          expect(child_portal.portal_designer?).to eq(false)
          discard_draft(@agent)
          destroy_child_portal(child_portal.id)
        end
      end
    end
  end
end
