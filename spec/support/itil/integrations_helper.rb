module Itil::IntegrationsHelper
  def create_aws_account(args)
    args = args.with_indifferent_access
    aws = FactoryBot.create(:integrations_aws_account,
      name: args[:name] || Faker::Lorem.characters(number: 30),
      service_type: args[:service_type] || Integrations::CloudService::SERVICE_TYPE[:aws],
      options: args[:options] || {},
      last_audit_time: args[:last_audit_time] || nil,
      status_code: args[:status_code] || nil,
      disabled: args[:disabled] || 0,
      cname: "aws_accounts",
      type: "aws"
    )
  end
end