# frozen_string_literal: true

module SearchStubHelper
  def stub_search_service_request(id_list, document)
    stub_request(:post, stub_path).
      to_return(status: 200, body: stub_response_body(id_list, document).to_json, headers: {})
  end

  def stub_response_body(id_list, document)
    {
      total: id_list.length,
      results: id_list.map { |id| {id: id, document: document} }
    }
  end

  def stub_path
    SearchService::Constants::QUERY_PATH % { account_id: @account.id }
  end
end
