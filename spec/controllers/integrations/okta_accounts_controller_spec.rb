require 'spec_helper'

describe Integrations::OktaAccountsController do
  include Itil::ProblemHelper

  setup :activate_authlogic
  let(:app_name) { Integrations::Constants::APP_NAMES[:okta] }
  let(:configuration_params) { { org_url: 'http://test_account.okta.com', api_token: 'test_token_1' } }
  let(:status_constant) { Integrations::OktaAccount::STATUS_CODE_TO_STR }
  let(:model_klass) { Integrations::OktaAccount }

  it_should_behave_like :CloudServiceAccountActions
end