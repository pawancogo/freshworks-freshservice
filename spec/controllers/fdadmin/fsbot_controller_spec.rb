require 'spec_helper'

describe Fdadmin::FsbotController do

    Fdadmin::FsbotController.skip_before_action :check_freshops_subdomain, :verify_signature
    
    it "should not enqueue bot worker when automation is passed and env is staging" do
        job_count = Sidekiq::Queues.jobs_by_worker["Scripts::FsBot"].size
        allow(Rails).to receive(:env) { "staging".inquiry }
        allow_any_instance_of(Scripts::FsBot).to(receive(:perform).and_return({type: :note, message: "Test"}))
        post :automate, params: { name_prefix: "fdadmin_", path_prefix: nil, automation: true, fsbot: {} }
        expect(response).to be_successful
        expect(response.body).to be_eql({"result":{type: :note, message: "Test"}}.to_json)
        expect(Sidekiq::Queues.jobs_by_worker["Scripts::FsBot"].size).to be_eql(job_count)
    end
end
