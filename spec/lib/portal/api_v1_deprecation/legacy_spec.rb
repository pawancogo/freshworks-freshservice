# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::ApiV1Deprecation::Legacy do

  describe '#Api V1 Deprecation Legacy' do
    context 'when content has v1 api' do
      it 'returns false for pages preview when user is v1 disable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { portal_page: { content: 'fs.com/itil/changes.json' }, preview_button: 'Preview'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns true for pages when user is v1 disable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { portal_page: { content: 'fs.com/itil/changes.json' }, publish_button: 'Save and Publish'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_truthy
      end

      it 'returns false for pages when user is v1 disable and erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { portal_page: { content: 'fs.com/itil/changes.json' }, publish_button: 'Save and Publish'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for pages when user is v1 enable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { portal_page: { content: 'fs.com/itil/changes.json' }, publish_button: 'Save and Publish', proceed_with_api_v1: true }
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for pages when user is v1 enable and erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { portal_page: { content: 'fs.com/itil/changes.json' }, publish_button: 'Save and Publish'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template preview when user is v1 disable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { portal_template: { header: 'fs.com/itil/changes.json' }, preview_button: 'Preview'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns true for template when user is v1 disable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { publish_button: 'Save and Publish', portal_template: { header: 'fs.com/itil/changes.json', head: nil }}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_truthy
      end

      it 'returns false for template when user is v1 disable and erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { publish_button: 'Save and Publish', portal_template: { header: 'fs.com/itil/changes.json' }}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template when user is v1 enable and erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { publish_button: 'Save and Publish', portal_template: { header: 'fs.com/itil/changes.json' }, proceed_with_api_v1: true }
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template when user is v1 enable and erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { publish_button: 'Save and Publish', portal_template: { header: 'fs.com/itil/changes.json' }}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end
    end

    context 'when content do not has v1 api' do
      it 'returns false for pages' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { portal_page: { content: 'fs.com/api/v2/changes' }, publish_button: 'Save and Publish'}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { publish_button: 'Save and Publish', portal_template: { header: 'fs.com/api/v2/changes' }}
        expect(Portal::ApiV1Deprecation::Legacy.new(params: params).deprecated?).to be_falsey
      end

      it 'raise error no params' do
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        expect(Portal::ApiV1Deprecation::Legacy.new(params: nil).deprecated?).to be_falsey
      end
    end
  end
end
