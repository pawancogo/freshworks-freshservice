# frozen_string_literal: true

module Integration
  module DocumentGenerator
    module RequestedDocumentSearchStubHelper
      def stub_requested_document_listview(ids:, total: nil, account_id: nil)
        account_id = resolved_requested_document_search_account_id(account_id)
        total = total.nil? ? ids.size : total
        payload = { 'total' => total, 'results' => ids }

        stub_requested_document_listview_http(account_id, payload)
        stub_search_client_listview(payload)
      end

      def requested_document_listview_url_pattern(account_id)
        host = Regexp.escape(SearchClient::Configuration.host.to_s)
        product = Regexp.escape(SearchClient::Configuration.product_name.to_s)
        %r{(https?://)?#{host}/v1/list/#{product}/#{account_id}/requesteddocumentanalytics}
      end

      private

      def resolved_requested_document_search_account_id(account_id)
        return account_id if account_id

        account_id = @account&.id if instance_variable_defined?(:@account) && @account
        return account_id if account_id

        account_id = Account.current&.id
        return account_id if account_id

        account_id = make_account_current.id if respond_to?(:make_account_current, true)
        raise Integration::SetupError, 'Account.current is nil; cannot stub requested document listview' if account_id.nil?

        account_id
      end

      def stub_requested_document_listview_http(account_id, payload)
        stub_request(:post, requested_document_listview_url_pattern(account_id))
          .to_return(status: 200, body: payload.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      def stub_search_client_listview(payload)
        allow(SearchClient::Client).to receive(:new).and_wrap_original do |method, *args, **kwargs|
          client = method.call(*args, **kwargs)
          allow(client).to receive(:get_listview).and_return(
            instance_double(SearchClient::Response, records: payload)
          )
          client
        end
      end
    end
  end
end
