# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SidekiqConstraint do

  # let(:admin_email) { "#{Faker::Name.first_name}@freshservice.com" }

  def domain
    Rails.env.test? ? 'freshservice-dev.com' : AppConfig['base_domain'][Rails.env]
  end

  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end

  def construct_admin_request(params, path = nil, method = "GET")
    env = env_for("admin.#{domain}/#{path}", {method: method, params: params})
    ActionDispatch::TestRequest.new(env)
  end

  it "Should not allow params over 180 days" do
    sidekiq_constraint = SidekiqConstraint.new
    request = construct_admin_request({days: '181', subdomain: 'admin', domain: domain}) # creating a mock request
    expect(sidekiq_constraint.matches?(request)).to be false
  end

  context "with admin login" do

    before_all do
      @admin_name = Faker::Name.first_name
      password = Faker::Internet.password
      @admin_email = "#{@admin_name}@freshservice.com"

      @user = AdminUser.new({ name: @admin_name,
                      email: @admin_email,
                      role: 9,
                      password: "#{password}Abc12*",
                      password_confirmation: "#{password}Abc12*",
                      active: true})
      @user.save!
    end

    it "Should allow params less than 180 days" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({days: '180', subdomain: 'admin', domain: domain}) # creating a mock request
      exp = 1.hour.from_now
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      expect(sidekiq_constraint.matches?(request)).to be true
    end

    it "should allow skipped paths" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}, "stylesheets") # creating a mock request
      exp = 1.hour.from_now
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      expect(sidekiq_constraint.matches?(request)).to be true
    end

    it "should not allow expired tokens" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}) # creating a mock request
      exp = 1.hour.ago
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      expect(sidekiq_constraint.matches?(request)).to be false
    end

    it "should return false for non-root user for POST path in sidekiq" do
      developer_name = Faker::Name.first_name
      password = Faker::Internet.password
      developer_email = "#{developer_name}@freshservice.com"
      developer_user = AdminUser.new({ name: developer_name,
                      email: developer_email,
                      role: 5,
                      password: "#{password}Abc12*",
                      password_confirmation: "#{password}Abc12*",
                      active: true})
      begin
        developer_user.save!
        sidekiq_constraint = SidekiqConstraint.new
        request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}, "sk/sidekiq/sq_us_blue", "POST") # creating a mock request
        exp = 1.hour.from_now
        payload = { email: developer_email, exp: exp.to_i }
        request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
        allow(Rails.env).to receive(:production?).and_return(true)
        expect(sidekiq_constraint.matches?(request)).to be false
      ensure
        developer_user&.destroy
      end
    end

    it "should return true for root user for POST path in sidekiq" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}, "sk/sidekiq/sq_us_blue", "POST") # creating a mock request
      exp = 1.hour.from_now
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      allow(Rails.env).to receive(:production?).and_return(true)
      expect(sidekiq_constraint.matches?(request)).to be true
    end

    it "should return false for user without access" do
      support_name = Faker::Name.first_name
      password = Faker::Internet.password
      support_email = "#{support_name}@freshservice.com"

      support_user = AdminUser.new({ name: support_name,
                      email: support_email,
                      role: 3,
                      password: "#{password}Abc12*",
                      password_confirmation: "#{password}Abc12*",
                      active: true})
      begin
        support_user.save!
        sidekiq_constraint = SidekiqConstraint.new
        request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}) # creating a mock request
        exp = 1.hour.from_now
        payload = { persistence_token: support_user.persistence_token, exp: exp.to_i }
        request.cookie_jar[:admin_user_credentials] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
        expect(sidekiq_constraint.matches?(request)).to be false
      ensure
        support_user&.destroy
      end
    end

    it "should connect respective sidekiq for valid color sq namespace" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}, "sk/sidekiq/sq_us_blue") # creating a mock request
      exp = 1.hour.from_now
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      expect(sidekiq_constraint.matches?(request)).to be true
      sidekiq_redis = nil
      Sidekiq.redis {  |c| sidekiq_redis = c }
      expect(sidekiq_redis.namespace).to be_eql("sqb")
    end

    it "should connect default sidekiq for invalid color in sq namespace" do
      sidekiq_constraint = SidekiqConstraint.new
      request = construct_admin_request({subdomain: 'admin', domain: "#{domain}"}, "sk/sidekiq/dummy") # creating a mock request
      exp = 1.hour.from_now
      payload = { email: @admin_email, exp: exp.to_i }
      request.cookie_jar[:freshops_session] = { value: JWT.encode(payload, AdminApiConfig['secret_key'], 'HS256'), domain: domain, expires: exp }
      expect(sidekiq_constraint.matches?(request)).to be true
      sidekiq_redis = nil
      Sidekiq.redis {  |c| sidekiq_redis = c }
      expect(sidekiq_redis.namespace).to be_eql('test')
    end
  end
end
