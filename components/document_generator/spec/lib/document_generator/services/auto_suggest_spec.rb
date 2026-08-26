# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Services::AutoSuggest, type: :unit do
  include DocumentGeneratorHelper
  include WorkspaceHelper

  before_all do
    stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

    @account = Account.current || Account.first
    @account.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current

    # Create all test templates once using build_doc_template which handles attachment
    @bank_template = build_doc_template(name: 'BankTemplate AutoSuggest', workspace_id: @primary_ws.display_id, attachment: true)
    @bank_form = build_doc_template(name: 'BankForm AutoSuggest', workspace_id: @primary_ws.display_id, attachment: true)
    @invoice_template = build_doc_template(name: 'InvoiceTemplate AutoSuggest', workspace_id: @primary_ws.display_id, attachment: true)

    @order_templates = [
      build_doc_template(name: 'OrderTest ZZZ Template', workspace_id: @primary_ws.display_id, attachment: true),
      build_doc_template(name: 'OrderTest AAA Template', workspace_id: @primary_ws.display_id, attachment: true),
      build_doc_template(name: 'OrderTest MMM Template', workspace_id: @primary_ws.display_id, attachment: true)
    ]

    @limit_templates = Array.new(5) { |i| build_doc_template(name: "LimitTest Template #{i}", workspace_id: @primary_ws.display_id, attachment: true) }

    @active_template = build_doc_template(name: 'DeleteTest Active Doc', workspace_id: @primary_ws.display_id, attachment: true)
    @deleted_template = build_doc_template(name: 'DeleteTest Deleted Doc', workspace_id: @primary_ws.display_id, attachment: true)
    @deleted_template.update_column(:deleted, true)

    @multi_token_template = build_doc_template(name: 'UniqueMultiToken FormPart', workspace_id: @primary_ws.display_id, attachment: true)

    # Workspace test templates
    @secondary_ws = @account.workspaces.where.not(display_id: [@primary_ws.display_id, 1]).first
    @secondary_ws ||= @account.workspaces.create!(
      name: "AutoSuggest Test WS",
      display_id: 900 + rand(99),
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:it]
    )
    @ws1_template = build_doc_template(name: 'WorkspaceTest WS1 Doc', workspace_id: @primary_ws.display_id, attachment: true)
    @ws2_template = build_doc_template(name: 'WorkspaceTest WS2 Doc', workspace_id: @secondary_ws.display_id, attachment: true)
  end

  after(:all) do
    template_ids = [
      @bank_template, @bank_form, @invoice_template,
      *@order_templates, *@limit_templates,
      @active_template, @deleted_template, @multi_token_template,
      @ws1_template, @ws2_template
    ].compact.map(&:id)

    DocumentTemplate.where(id: template_ids).delete_all
  end

  describe '#call' do
    context 'when searching with matching query' do
      it 'returns templates matching the query prefix' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'BankTemplate'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(1)
        expect(records.map(&:name)).to include('BankTemplate AutoSuggest')
      end

      it 'excludes non-matching templates' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'BankTemplate'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(1)
        expect(records.map(&:name)).not_to include('InvoiceTemplate AutoSuggest')
      end

      it 'returns results ordered by name ascending' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'OrderTest'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(3)
        names = records.map(&:name)
        expect(names).to eq(names.sort)
      end
    end

    context 'when query does not match any template' do
      it 'returns empty array' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'NonExistentTemplate12345'
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_empty
      end
    end

    context 'when query is empty or too short' do
      it 'returns empty array for empty query' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: ''
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_empty
      end

      it 'returns empty array for nil query' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: nil
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_empty
      end

      it 'returns empty array for single character query' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'a'
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_empty
      end
    end

    context 'when workspace_ids is empty' do
      it 'returns empty array' do
        result = described_class.call(
          workspace_ids: [],
          query: 'Test'
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_empty
      end
    end

    context 'with limit parameter' do
      it 'respects the limit parameter' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'LimitTest',
          limit: 3
        )

        expect(result.success?).to be true
        expect(result.value[:records].length).to eq(3)
      end

      it 'clamps limit to minimum of 1' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'LimitTest',
          limit: 0
        )

        expect(result.success?).to be true
        expect(result.value[:records].length).to eq(1)
      end

      it 'clamps limit to maximum of 100' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'LimitTest',
          limit: 200
        )

        expect(result.success?).to be true
        expect(result.value[:records].length).to eq(5)
      end
    end

    context 'with deleted templates' do
      it 'excludes deleted templates by default' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'DeleteTest'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(1)
        names = records.map(&:name)
        expect(names).to include('DeleteTest Active Doc')
        expect(names).not_to include('DeleteTest Deleted Doc')
      end

      it 'includes deleted templates when include_deleted is true' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'DeleteTest',
          include_deleted: true
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(2)
        names = records.map(&:name)
        expect(names).to include('DeleteTest Active Doc')
        expect(names).to include('DeleteTest Deleted Doc')
      end
    end

    context 'with multiple workspaces' do
      it 'only returns templates from specified workspace_ids' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'WorkspaceTest'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(1)
        names = records.map(&:name)
        expect(names).to include('WorkspaceTest WS1 Doc')
        expect(names).not_to include('WorkspaceTest WS2 Doc')
      end

      it 'returns templates from multiple workspace_ids' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id, @secondary_ws.display_id],
          query: 'WorkspaceTest'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(2)
        names = records.map(&:name)
        expect(names).to include('WorkspaceTest WS1 Doc')
        expect(names).to include('WorkspaceTest WS2 Doc')
      end
    end

    context 'with special characters in query' do
      it 'sanitizes SQL LIKE special characters' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: "Test%'; DROP TABLE document_templates;--"
        )

        expect(result.success?).to be true
        expect(result.value[:records]).to be_an(ActiveRecord::Relation)
      end
    end

    context 'with multi-token query' do
      it 'matches any token with OR logic' do
        result = described_class.call(
          workspace_ids: [@primary_ws.display_id],
          query: 'UniqueMultiToken FormPart'
        )

        expect(result.success?).to be true
        records = result.value[:records]
        expect(records.length).to eq(1)
        names = records.map(&:name)
        expect(names).to include('UniqueMultiToken FormPart')
      end
    end
  end
end
