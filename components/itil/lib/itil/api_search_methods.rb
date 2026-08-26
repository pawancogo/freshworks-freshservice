# frozen_string_literal: true
module Itil
  module ApiSearchMethods
    private

    def handle_query
      params[:query] = "(#{JSON.parse(params[:query].strip)})".dup
      RequestStore.store[:itil_filter_workspace] = current_context
      params[:workspace_id] = RequestStore.store[:itil_filter_workspace].display_id if Workspace.multi_workspace_mode?
    end

    def handle_es_search_errors(&block)
      begin
        yield
      rescue => e
        @error_msg = "SearchService Error - #{e.message}"
        Rails.logger.info("#{@error_msg} for account id #{Account.current.id} and user_id #{User.current.id} in ES Itil #{cname} Filter Search")
        NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error in Itil #{cname} ES Filter Search - #{@error_msg}" })
      end
    end
  end
end
