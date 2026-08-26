require 'spec_helper'

RSpec.describe Integrations::AzureAdAccountsController do
  include Itil::ProblemHelper

  setup :activate_authlogic
  let(:app_name) { Integrations::Constants::APP_NAMES[:azure_ad] }
  let(:configuration_params) { { active_directory_domain: 'http://test.onmicrosoft.com', client_id: 'test1-clientid2-generated3-for4-azure5', secret_key: 'test_secret_key' } }
  let(:status_constant) { Integrations::AzureAdAccount::STATUS_CODE_TO_STR }
  let(:model_klass) { Integrations::AzureAdAccount }

  it_should_behave_like :CloudServiceAccountActions
end