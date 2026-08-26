# frozen_string_literal: true

class SampleDataLoaderController < ApiApplicationController
  skip_before_action :before_load_object, :load_object, :after_load_object, only: :load_sample_data
  before_action :permit_params, :validate_module_params, :ensure_na_region_signup, :ensure_trial_account, only: :load_sample_data
  before_action_for_account :ensure_single_workspace, :validate_unsupported_modules, mode: :itsm, only: :load_sample_data

  ALLOWED_MODULES = %w[ticket change problem release purchase_order solution_article software contract inventory].freeze
  ESM_CLOUD_SUPPORTED_MODULES = %w[ticket solution_article].freeze

  def load_sample_data
    success_modules = []
    failed_modules = []

    params[:modules].each do |module_name|
      begin
        ::Account.current.esm_cloud_type? ? populate_esm_seed(module_name.downcase) : populate_seed(module_name.downcase)
        success_modules << module_name
      rescue => e
        Rails.logger.error "Error while loading sample data for module  #{module_name}, #{e.message} : #{e.backtrace}"
        NewRelic::Agent.notice_error(e)
        failed_modules << module_name
      end
    end
    response = {
      success_modules: success_modules,
      failed_modules: failed_modules
    }

    @json_response = response.to_json
    render '/json_response', status: :ok
  end

  private

  def permit_params
    params.require(cname).permit(modules: [])
  end

  def validate_module_params
    modules = params[cname][:modules]
    render_base_error('Invalid Module', 400) unless valid_module_names?(modules.map(&:downcase))
  end

  def valid_module_names?(modules)
    modules.present? && (modules - ALLOWED_MODULES).empty?
  end

  def ensure_single_workspace
    render_base_error('Account is not in single WS mode', 400) unless Account.current.workspaces.single_workspace_mode
  end

  def validate_unsupported_modules
    render_base_error('Unsupported Module', 400) if Account.current.esm_cloud_type? &&
      params[cname][:modules].map(&:downcase).any? { |module_name| !self.class::ESM_CLOUD_SUPPORTED_MODULES.include?(module_name) }
  end

  def ensure_trial_account
    render_base_error('Account is not in trial mode', 400) unless Account.current.subscription_from_cache.trial?
  end

  def ensure_na_region_signup
    render_base_error('Account is not in NA region', 400) unless Account.current.na_region_signup?
  end

  def populate_seed(module_name)
    # Temporary module_name check added to modify ticket seeding for Incident Management  using the new FixtureHandler service.
    # This check will be removed once all modules transition to FixtureHandler.

    if module_name.eql?('ticket')
      Seeds::FixtureHandler.seed(:workspace, [module_name])
    else
      SeedFu::PopulateSeed.populate(fixture_path, ["#{module_name}.rb"])
    end
  end

  def populate_esm_seed(module_name)
    primary_ws = ::Workspace.primary_workspace.make_current
    seeding_params = {
      workspace_id: primary_ws.display_id,
      workspace_name: primary_ws.name,
      template_type: ::Workspace::TEMPLATE_TYPE_BY_ID[primary_ws.template_type],
      primary: true,
      state: primary_ws.state,
    }
    ::Current.workspace_creation_seeding = seeding_params

    if module_name.eql?('ticket')
      ::SeedFu::PopulateSeed.populate('db/itil/fixtures/workspaces', ['10750w_tickets.rb'])
    else
      ::SeedFu::PopulateSeed.populate(fixture_path, ["#{module_name}.rb"])
    end
  end

  def fixture_path
    File.join(Workspace::INDUSTRY_FIXTURES_PATH, industry)
  end

  def industry
    'default'
  end
end
