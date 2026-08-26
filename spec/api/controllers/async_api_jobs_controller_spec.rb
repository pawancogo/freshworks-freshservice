require 'spec_helper'
require_relative 'shared_jobs_controller_spec.rb'
RSpec.describe AsyncApiJobsController, type: :controller, v2_controller: true do
  include AsyncApiJobsHelper
  include JsonPattern
  include TestCaseMethods
  before do
    setup
    common_setup
  end
  def common_setup
    @user = @account.users.create(name: Faker::Name.name, email: Faker::Internet.email)
  end

  def merge_params(hsh)
    request_params.merge(hsh)
  end

  include_examples 'invalid request id'
  include_examples 'intermediate status job'
  include_examples 'successful status job'
  include_examples 'access denied'

end
