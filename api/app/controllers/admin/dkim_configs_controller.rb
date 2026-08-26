# frozen_string_literal: true
module Admin
  class DkimConfigsController < ApiApplicationController
    include GlobalOnlyModuleValidationConcern

    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:verify, :destroy, :show]
    before_action :load_object, only: [:create, :verify, :destroy, :show]
    skip_before_action :before_build_object, :build_object, only: [:create]

    def index
      super
      meta = { has_next: response.headers['Link'].present? }
      render_view(DkimConfigBlueprint, @items, :ok, view: :private_index, root: :dkim_configs, meta: meta)
    end

    def create
      result = DkimConfigService.call(domain: @item.email_domain, selector: @item.selector, action: :create)
      render_error(:dkim_record_already_exists) and return unless result[:success]
      update_dkim_config(result[:response])
      render_view(DkimConfigBlueprint, @item, :created, view: :private_show, root: :dkim_config)
    end

    def show
      render_view(DkimConfigBlueprint, @item, :ok, view: :private_show, root: :dkim_config)
    end

    def destroy
      result = DkimConfigService.call(domain: @item.email_domain, action: :delete)
      render_error(:invalid_dkim_config) and return unless result[:success]
      @item.disable!
      head :no_content
    end

    def verify
      result = DkimConfigService.call(domain: @item.email_domain, action: :verify)
      render_error(:invalid_dkim_config) and return unless result[:success]
      update_dkim_config(result[:response])
      DkimConfigNotifier.send_with_sidekiq(:send_notification_to_admins, @item, current_user) if @item.verified?
      @response_data = {
        status: @item.status,
        dkim_config: @item.dkim_config
      }
      render '/response'
    end

    private

    def render_error(code)
      # handled for client platform request fail scenario
      render_request_error(code, :bad_request, { domain: @item.email_domain })
    end

    def scoper
      current_account.dkim_configs
    end

    def update_dkim_config(response)
      @item.set_status_and_records(status: response['verified'], dkim_config: response['records'])
    end

    def paginate_items(items)
      super(items.order(DkimConfigConstants::DEFAULT_ORDER_BY))
    end
  end
end
