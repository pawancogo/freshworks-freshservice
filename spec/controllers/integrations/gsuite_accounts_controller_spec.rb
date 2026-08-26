require 'spec_helper'

RSpec.describe Integrations::GsuiteAccountsController do
  include Itil::ProblemHelper

  setup :activate_authlogic
  let(:app_name) { Integrations::Constants::APP_NAMES[:gsuite] }
  let(:configuration_params) { { private_key_identifier: "test1234private_key_idtest1234", private_key: "test_private_key", client_email: "test-gsuite@test-gsuite-275206.iam.gserviceaccount.com", domain: "test_domain", subject: "test_subject" } }
  let(:status_constant) { Integrations::GsuiteAccount::STATUS_CODE_TO_STR }
  let(:model_klass) { Integrations::GsuiteAccount }

  it_should_behave_like :CloudServiceAccountActions
end