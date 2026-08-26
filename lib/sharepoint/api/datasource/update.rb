# frozen_string_literal: true

class Sharepoint::Api::Datasource::Update
  def initialize(params:)
    @datasource_id = params[:datasource_id]
    @params = params
    @account = Account.current
  end

  def call
    FederatedSearch::Datasource::Update.new(params: {datasource_id: @datasource_id, body: body}).call
  end

  def body
    # search platform accepts allowed_list as a string, which is escaped/delimited using \",\"
    # ['https://suryadavinci.sharepoint.com/sites/site1', 'https://suryadavinci.sharepoint.com/sites/site2']
    # "https://suryadavinci.sharepoint.com/sites/site1\",\"https://suryadavinci.sharepoint.com/sites/site2"
    {
      params: {
        allowed_list: (@params[:site_ids] || []).join("\",\"")
      }
    }
  end
end
