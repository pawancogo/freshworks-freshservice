require 'spec_helper'
load 'spec/support/document_data_generator.rb'

RSpec.describe DocumentGenerator::Services::RequestedDocumentFilterService do
  def find_column_name(template_id, field_name)
    template = DocumentTemplate.find(template_id)
    field = template.form.fields.find { |f| f.name == field_name }
    field.column_name
  end

  def test_requested_documents_search(
    user_id:,
    view_docs_workspaces:,
    view_restricted_workspaces:,
    scope_config:,
    expected_fql:,
    expected_ids:,
    expected_count:,
    conditions:,
    search_term: "",
    search_params: {},
    exact_match: false
  )
    user = double('User', id: user_id)
    allow(user).to receive(:privileged_workspace_from_cache).and_return({
      generate_view_docs: view_docs_workspaces,
      generate_view_restricted_docs: view_restricted_workspaces
    })
    allow(user).to receive(:privileged_workspaces_groups_by_scope)
      .with('requested_document', :generate_view_docs)
      .and_return(scope_config)
    
    query_params = RequestedDocument::QueryParams.new(conditions:, **search_params)
    fql = RequestedDocument::FqlBuilder.new(user:, conditions: query_params.conditions).build
    expect(fql).to eq(expected_fql)
    
    result = DocumentDataGenerator.search(search_term, fql, query_params)
    
    expect(result["total"]).to eq(expected_count)
    result_ids = result["results"].map { |r| r["id"] }
    if search_params[:sort_order].present? || exact_match
      expect(result_ids).to eq(expected_ids)
    else
      expect(result_ids).to contain_exactly(*expected_ids)
    end
  end
end
