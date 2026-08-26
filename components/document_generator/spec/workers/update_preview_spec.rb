# frozen_string_literal: true

require 'spec_helper'
require_relative '../document_generator_helper.rb'
RSpec.describe Catalog::UpdatePreview, type: :worker do
  include DocumentGeneratorHelper

  before do
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    primary_workspace = Workspace.primary_workspace
    @template = build_doc_template(name: 'Template 2', esign_app_id: 10151, workspace_id: primary_workspace.id, attachment: true)
    @catalog_item = build_catalog_item(workspace_id: primary_workspace.display_id, template_id: @template.id)
    @requested_item = build_requested_item(workspace_id: primary_workspace.display_id, catalog_item_id: @catalog_item.id)
  end

  describe '#perform' do
    context 'when requested_item exists' do
      before do
        requested_catalog_items_relation = double('RequestedCatalogItemsRelation')
        allow(Account.current).to receive(:requested_catalog_items).and_return(requested_catalog_items_relation)
        allow(requested_catalog_items_relation).to receive(:find_by).with(id: @requested_item.id).and_return(@requested_item)
      end

      it 'calls document_resolve_and_generate with lock' do
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: 'code' }
        expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
        expect(I18n).not_to receive(:locale=)

        subject.perform(params)
      end

      it 'sets locale from account when user_id is present but user is not found' do
        params = { requested_item_id: @requested_item.id, user_id: 99999, resolved_properties: {}, preview_code: 'code' }

        expect(User).to receive(:find_by).with(id: 99999).and_return(nil)
        expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
        expect(I18n).to receive(:locale=).with(Account.current.language)

        subject.perform(params)
      end

      it 'does not set locale when user_id is not present' do
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: 'code' }

        expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
        expect(I18n).not_to receive(:locale=)

        subject.perform(params)
      end

      it 'calls set_current_user with params' do
        params = { requested_item_id: @requested_item.id, current_user_id: 123, resolved_properties: {}, preview_code: 'code' }

        expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
        expect_any_instance_of(described_class).to receive(:set_current_user).with(params)

        subject.perform(params)
      end

      it 'finds requested_item by id and calls document_resolve_and_generate' do
        params = { requested_item_id: @requested_item.id, resolved_properties: { test: 'value' }, preview_code: 'code' }

        expect_any_instance_of(described_class).to receive(:document_resolve_and_generate).with(
          @requested_item,
          { test: 'value' },
          'code',
          template_key: nil
        )

        subject.perform(params)
      end

      context 'with signature_meta' do
        let(:requested_doc) { double('RequestedDocument', add_signature_meta: nil, save!: true) }
        let(:signature_meta) { { signers: [{ name: 'John', email: 'john@example.com' }] } }
        let(:built_signature_meta) { { signatures: [{ name: 'John', email: 'john@example.com' }] } }

        before do
          allow(@requested_item).to receive(:active_requested_document).and_return(requested_doc)
          allow(::DocumentGenerator::SignatureUtils).to receive(:build_signature_meta)
            .with(requested_doc, signature_meta)
            .and_return(built_signature_meta)
        end

        it 'adds signature meta to requested_document and saves' do
          params = {
            requested_item_id: @requested_item.id,
            resolved_properties: {},
            preview_code: 'code',
            signature_meta: signature_meta
          }

          expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
          expect(requested_doc).to receive(:add_signature_meta).with(signatures: built_signature_meta)
          expect(requested_doc).to receive(:assign_page_layout_and_coordinate_system_from_template!)
          expect(requested_doc).to receive(:save!)

          subject.perform(params)
        end

        it 'calls assign_page_layout_and_coordinate_system_from_template! when signature_meta is present' do
          params = {
            requested_item_id: @requested_item.id,
            resolved_properties: {},
            preview_code: 'code',
            signature_meta: signature_meta
          }

          allow_any_instance_of(described_class).to receive(:document_resolve_and_generate)
          allow(requested_doc).to receive(:add_signature_meta)
          allow(requested_doc).to receive(:assign_page_layout_and_coordinate_system_from_template!)
          allow(requested_doc).to receive(:save!)

          subject.perform(params)

          expect(requested_doc).to have_received(:assign_page_layout_and_coordinate_system_from_template!)
        end
      end

      context 'without signature_meta' do
        it 'does not process signature meta when signature_meta is blank' do
          params = {
            requested_item_id: @requested_item.id,
            resolved_properties: {},
            preview_code: 'code',
            signature_meta: nil
          }

          expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
          expect(@requested_item).not_to receive(:active_requested_document)

          subject.perform(params)
        end

        it 'does not process signature meta when signature_meta is empty string' do
          params = {
            requested_item_id: @requested_item.id,
            resolved_properties: {},
            preview_code: 'code',
            signature_meta: ''
          }

          expect_any_instance_of(described_class).to receive(:document_resolve_and_generate)
          expect(@requested_item).not_to receive(:active_requested_document)

          subject.perform(params)
        end
      end
    end

    context 'lock acquisition error' do
      before do
        allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
      end

      it 'executes full rescue path: logs warning, creates error, stores in redis, and re-raises' do
        preview_code = 'preview_cover'
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: preview_code }
        error_response = {
          status: ::DocumentGenerator::Constants::FAILED,
          error_code: 'another_generation_in_progress',
        }

        allow(Rails.logger).to receive(:warn).and_call_original
        expect(BaseRedis).to receive(:set_key_and_expiry).with(preview_code, error_response.to_json)

        expect do
          subject.perform(params)
        end.to raise_error(Result::Error) do |error|
          expect(error.code).to eq(:another_generation_in_progress)
        end

        expect(Rails.logger).to have_received(:warn).with("UPDATE-PREVIEW-LOCKED item:#{@requested_item.id}")
      end

      it 'logs warning and raises error when lock is acquired' do
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: 'code' }

        expect(Rails.logger).to receive(:warn).with("UPDATE-PREVIEW-LOCKED item:#{@requested_item.id}")

        expect do
          subject.perform(params)
        end.to raise_error(Result::Error) do |error|
          expect(error.code).to eq(:another_generation_in_progress)
        end
      end

      it 'stores error in redis when preview_code is present' do
        preview_code = 'preview123'
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: preview_code }
        error_response = {
          status: ::DocumentGenerator::Constants::FAILED,
          error_code: 'another_generation_in_progress',
        }

        expect(Rails.logger).to receive(:warn)
        expect(BaseRedis).to receive(:set_key_and_expiry).with(preview_code, error_response.to_json)

        expect do
          subject.perform(params)
        end.to raise_error(Result::Error)
      end

      it 'does not store error in redis when preview_code is blank' do
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: nil }

        expect(Rails.logger).to receive(:warn)
        expect(BaseRedis).not_to receive(:set_key_and_expiry)

        expect do
          subject.perform(params)
        end.to raise_error(Result::Error)
      end

      it 'does not store error in redis when preview_code is empty string' do
        params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: '' }

        expect(Rails.logger).to receive(:warn)
        expect(BaseRedis).not_to receive(:set_key_and_expiry)

        expect do
          subject.perform(params)
        end.to raise_error(Result::Error)
      end
    end

    context 'when Result::Error is raised from execute_update_logic' do
      before do
        requested_catalog_items_relation = double('RequestedCatalogItemsRelation')
        allow(Account.current).to receive(:requested_catalog_items).and_return(requested_catalog_items_relation)
        allow(requested_catalog_items_relation).to receive(:find_by).with(id: @requested_item.id).and_return(@requested_item)
        allow(BaseRedis).to receive(:with_lock).and_yield
      end

      context 'when error code is :previous_signature_cancellation_failed' do
        it 'logs warning, stores error in redis when preview_code present, and re-raises' do
          preview_code = 'preview_prev_sig'
          params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: preview_code }
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'previous_signature_cancellation_failed',
          }

          allow_any_instance_of(described_class).to receive(:document_resolve_and_generate)
            .and_raise(Result::Error.new(code: :previous_signature_cancellation_failed))

          allow(Rails.logger).to receive(:warn).and_call_original
          expect(BaseRedis).to receive(:set_key_and_expiry).with(preview_code, error_response.to_json)

          expect do
            subject.perform(params)
          end.to raise_error(Result::Error) do |e|
            expect(e.code).to eq(:previous_signature_cancellation_failed)
          end

          expect(Rails.logger).to have_received(:warn).with("UPDATE-PREVIEW-PREVIOUS-SIGNATURE-CANCELLATION-FAILED item:#{@requested_item.id}")
        end

        it 'does not store error in redis when preview_code is blank' do
          params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: nil }

          allow_any_instance_of(described_class).to receive(:document_resolve_and_generate)
            .and_raise(Result::Error.new(code: :previous_signature_cancellation_failed))
          expect(Rails.logger).to receive(:warn).with("UPDATE-PREVIEW-PREVIOUS-SIGNATURE-CANCELLATION-FAILED item:#{@requested_item.id}")
          expect(BaseRedis).not_to receive(:set_key_and_expiry)

          expect do
            subject.perform(params)
          end.to raise_error(Result::Error) do |e|
            expect(e.code).to eq(:previous_signature_cancellation_failed)
          end
        end
      end

      context 'when error code is something other than :previous_signature_cancellation_failed' do
        it 're-raises without storing error in redis (only previous_signature_cancellation_failed is stored)' do
          params = { requested_item_id: @requested_item.id, resolved_properties: {}, preview_code: 'code' }

          allow_any_instance_of(described_class).to receive(:document_resolve_and_generate)
            .and_raise(Result::Error.new(code: :some_other_error))

          expect(BaseRedis).not_to receive(:set_key_and_expiry)

          expect do
            subject.perform(params)
          end.to raise_error(Result::Error) do |e|
            expect(e.code).to eq(:some_other_error)
          end
        end
      end
    end

    describe '#store_error_in_redis' do
      it 'stores error response with correct format' do
        preview_code = 'preview123'
        error = Result::Error.new(code: :test_error)
        error_response = {
          status: ::DocumentGenerator::Constants::FAILED,
          error_code: 'test_error',
        }

        worker = described_class.new
        expect(BaseRedis).to receive(:set_key_and_expiry).with(preview_code, error_response.to_json)

        worker.send(:store_error_in_redis, preview_code, error)
      end

      it 'builds error_response with FAILED status and persists via BaseRedis.set_key_and_expiry' do
        preview_code = 'cover_key'
        error = Result::Error.new(code: :another_generation_in_progress)
        expected_json = { status: ::DocumentGenerator::Constants::FAILED, error_code: 'another_generation_in_progress' }.to_json

        worker = described_class.new
        expect(BaseRedis).to receive(:set_key_and_expiry).with(preview_code, expected_json)

        worker.send(:store_error_in_redis, preview_code, error)
      end
    end
  end
end
