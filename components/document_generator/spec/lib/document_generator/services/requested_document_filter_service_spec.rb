require 'spec_helper'
load 'spec/support/document_data_generator.rb'

RSpec.describe DocumentGenerator::Services::RequestedDocumentFilterService do
  def find_column_name(template_id, field_name)
    template = DocumentTemplate.find(template_id)
    field = template.form.fields.find { |f| f.name == field_name }
    field.column_name
  end

  def test_requested_documents_filter(
    user_id:,
    view_docs_workspaces:,
    view_restricted_workspaces:,
    scope_config:,
    expected_fql:,
    expected_ids:,
    expected_count:,
    conditions:,
    filter_params:
  )
    user = double('User', id: user_id)
    allow(user).to receive(:privileged_workspace_from_cache).and_return({
      generate_view_docs: view_docs_workspaces,
      generate_view_restricted_docs: view_restricted_workspaces
    })
    allow(user).to receive(:privileged_workspaces_groups_by_scope)
      .with('requested_document', :generate_view_docs)
      .and_return(scope_config)

    filter_params = filter_params.compact

    query_params = RequestedDocument::QueryParams.new(conditions:, **filter_params)
    service = DocumentGenerator::Services::RequestedDocumentFilterService.new(user:, query_params:)
    fql_query = RequestedDocument::FqlBuilder.new(user:, conditions: query_params.conditions).build
    expect(fql_query).to eq(expected_fql)
    result = service.call
    expect(result.success?).to be(true)
    expect(result.value[:meta][:count]).to be(expected_count)

    if filter_params[:sort_order].present?
      expect(result.value[:records].map(&:id)).to eq(expected_ids)
    else
      expect(result.value[:records].map(&:id)).to contain_exactly(*expected_ids)
    end
  end

end
