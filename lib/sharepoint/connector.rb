module Sharepoint
  class Connector
    SYNC_STATUSES = {
      syncing: 'SYNCING',
      partially_succeeded: 'PARTIALLY_SUCCEEDED'
    }.freeze
    def initialize(id: nil, resource: nil)
      @account = Account.current
      @integrated_resource = resource || @account.sharepoint_integration.integrated_resources.find_by(id: id)
    end

    def self.all
      return [] unless (sharepoint_app = Account.current.sharepoint_integration)
      sharepoint_app.integrated_resources.map do |resource|
        Sharepoint::Connector.new(resource: resource)
      end
    end

    def self.all_datasources
      FederatedSearch::Datasource::Index.new.call
    end

    def installed?
      @integrated_resource.present?
    end

    def update_datasource(params)
      params = params.slice(:site_ids)
      Sharepoint::Api::Datasource::Update.new(params: params.merge(datasource_id: datasource_id)).call
      activate_datasource
    end

    def selected_sites
      datasource[:params][:allowed_list].to_s.gsub(/\\/, "").split("\",\"")
    end

    def datasource
      FederatedSearch::Datasource::GetDatasource.new(datasource_id: datasource_id).call
    end

    def create_datasource(params = {})
      response = Sharepoint::Api::Datasource::Create.new(params: config_data.merge(params)).call
      return false unless response.success?
      self.datasource_id = response.body.with_indifferent_access[:id]
      save
    end

    def activate_datasource
      FederatedSearch::Datasource::Activate.new(datasource_id: datasource_id).call
    end

    def sync_history
      FederatedSearch::Datasource::SyncHistory.new(datasource_id: datasource_id).call
    end

    def cached_sync_history
      @sync_history ||= sync_history
    end

    def sync_history_with_processed_status
      cached_sync_history.each do |record|
        next if record['status'] == SYNC_STATUSES[:syncing]
        record['status'] = SYNC_STATUSES[:partially_succeeded] if record['docs_failed'].to_i > 0
      end
    end
    def sync_details(params)
      FederatedSearch::Datasource::SyncDetails.new(params.merge(datasource_id: datasource_id,  action: params[:action_type])).call
    end

    def datasource_id=(value)
      self.config_data = self.config_data.merge(datasource_id: value)
    end

    def delete_datasource
      return unless datasource_id
      FederatedSearch::Datasource::Delete.new(datasource_id: datasource_id).call
    end

    def non_personal_sites(skip_token: nil)
      sites(skip_token: skip_token).body.map(&:with_indifferent_access)
        .select { |site| !site[:personal] && site[:display_name] }
        .sort_by { |site| site[:display_name].to_s.downcase }
    end

    def sites(skip_token: nil)
      @_sites ||= FederatedSearch::Datasource::Crawlable.new(datasource_id: datasource_id, skip_token: skip_token).call
    end

    def next_page_skip_token
      sites.headers['skip_token']
    end

    # def non_personal_sites
    #   sites[:value]
    #     .select { |site| !site[:isPersonalSite] && site[:displayName] }
    #     .sort_by { |site| site[:displayName].to_s.downcase }
    # end
    # 
    # def sites
    #   Sharepoint::Api::Sites.new(tenant_id: tenant_id).call
    # end

    def domain
      config_data[:domain]
    end

    def datasource_id
      config_data[:datasource_id]
    end

    def tenant_id
      config_data[:tenant_id]
    end

    def method_missing(method, *args)
      return @integrated_resource.send(method, *args) if @integrated_resource.respond_to?(method)
      super
    end
  end
end
